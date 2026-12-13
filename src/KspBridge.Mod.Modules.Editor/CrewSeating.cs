using KspBridge.Mod.Core;
using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Modules.Editor
{
    /// <summary>The seats of one crewable part: its id and name, and per seat the seated crew name (null for an empty seat).</summary>
    public sealed class CrewPartSeats
    {
        private readonly string[] seats;

        public CrewPartSeats(uint id, string partName, IEnumerable<string> seats)
        {
            Id = id;
            PartName = partName;
            this.seats = seats.ToArray();
        }

        public uint Id { get; }
        public string PartName { get; }
        public IReadOnlyList<string> Seats => seats;

        internal CrewPartSeats WithSeat(int seat, string crew)
        {
            string[] changed = (string[])seats.Clone();
            changed[seat] = crew;
            return new CrewPartSeats(Id, PartName, changed);
        }
    }

    /// <summary>A crewable part of a loaded ship as the game made it: id, name and number of seats.</summary>
    public sealed class CrewPartShape
    {
        public CrewPartShape(uint id, string partName, int seatCount)
        {
            Id = id;
            PartName = partName;
            SeatCount = seatCount;
        }

        public uint Id { get; }
        public string PartName { get; }
        public int SeatCount { get; }
    }

    /// <summary>The crew assignment of a ship: every crewable part with its seats. Never changed after it is built.</summary>
    public sealed class CrewLayout
    {
        public CrewLayout(IEnumerable<CrewPartSeats> parts) => Parts = parts.ToList();

        public IReadOnlyList<CrewPartSeats> Parts { get; }

        public CrewPartSeats Find(uint partId) => Parts.FirstOrDefault(p => p.Id == partId);

        /// <summary>Where <paramref name="crew"/> sits (names are compared exactly).</summary>
        public bool TryFindCrew(string crew, out CrewPartSeats part, out int seat)
        {
            foreach (CrewPartSeats candidate in Parts)
            {
                for (int i = 0; i < candidate.Seats.Count; i++)
                {
                    if (candidate.Seats[i] == crew)
                    {
                        part = candidate;
                        seat = i;
                        return true;
                    }
                }
            }
            part = null;
            seat = -1;
            return false;
        }

        public bool SameAs(CrewLayout other)
            => Parts.Count == other.Parts.Count
               && Parts.Zip(other.Parts, (a, b) => a.Id == b.Id && a.PartName == b.PartName && a.Seats.SequenceEqual(b.Seats)).All(same => same);

        internal CrewLayout With(uint partId, int seat, string crew)
            => new CrewLayout(Parts.Select(p => p.Id == partId ? p.WithSeat(seat, crew) : p));
    }

    /// <summary>KSP-independent rules of seating crew in the editor. Every function leaves its input alone and refuses with BadRequest. Unit tested.</summary>
    public static class CrewSeating
    {
        public static CrewLayout Assign(CrewLayout layout, uint partId, string crew, int? seat)
        {
            CrewPartSeats part = layout.Find(partId);
            if (part == null)
                throw BridgeException.BadRequest("part " + partId + " is not a crewable part of the ship; see editor_get_crew");
            if (seat.HasValue && (seat.Value < 0 || seat.Value >= part.Seats.Count))
                throw BridgeException.BadRequest("seat " + seat.Value + " does not exist; part " + partId + " has seats 0 to " + (part.Seats.Count - 1));

            if (layout.TryFindCrew(crew, out CrewPartSeats seatedIn, out int seatedAt))
            {
                if (seat.HasValue && seatedIn.Id == partId && seatedAt == seat.Value)
                    return layout;
                throw BridgeException.BadRequest(crew + " already sits in part " + seatedIn.Id + " seat " + seatedAt + "; call editor_remove_crew first");
            }

            int target;
            if (seat.HasValue)
            {
                if (part.Seats[seat.Value] != null)
                    throw BridgeException.BadRequest("seat " + seat.Value + " of part " + partId + " is taken by " + part.Seats[seat.Value]);
                target = seat.Value;
            }
            else
            {
                target = -1;
                for (int i = 0; i < part.Seats.Count && target < 0; i++)
                {
                    if (part.Seats[i] == null)
                        target = i;
                }
                if (target < 0)
                    throw BridgeException.BadRequest("part " + partId + " has no empty seat");
            }
            return layout.With(partId, target, crew);
        }

        public static CrewLayout Remove(CrewLayout layout, string crew)
        {
            if (!layout.TryFindCrew(crew, out CrewPartSeats part, out int seat))
                throw BridgeException.BadRequest(crew + " is not seated in the ship; see editor_get_crew");
            return layout.With(part.Id, seat, null);
        }

        /// <summary>
        /// The layout of a ship the game just loaded after an edit: a part with the same id and name as in <paramref name="before"/> keeps
        /// its seats, every other part (a new one) has all seats empty, and a part that is not in <paramref name="afterParts"/> is dropped.
        /// </summary>
        public static CrewLayout Carry(CrewLayout before, IEnumerable<CrewPartShape> afterParts)
            => new CrewLayout(afterParts.Select(shape =>
            {
                string[] seats = new string[shape.SeatCount];
                CrewPartSeats old = before.Find(shape.Id);
                if (old != null && old.PartName == shape.PartName)
                {
                    for (int i = 0; i < seats.Length && i < old.Seats.Count; i++)
                        seats[i] = old.Seats[i];
                }
                return new CrewPartSeats(shape.Id, shape.PartName, seats);
            }));

        /// <summary>A ship that had no parts has nothing to keep: the game's own layout of the first part stays.</summary>
        public static bool ShouldRestore(bool originalEmpty) => !originalEmpty;

        /// <summary>Only a roster member of kind Crew or Tourist who is Available can be seated.</summary>
        public static void CheckCandidate(string name, bool inRoster, string type, string status)
        {
            if (!inRoster)
                throw BridgeException.BadRequest("'" + name + "' is not in the crew roster; use a name from editor_get_crew available");
            if (type != "Crew" && type != "Tourist")
                throw BridgeException.BadRequest("'" + name + "' is of kind " + type + "; only Crew and Tourist can be seated");
            if (status != "Available")
                throw BridgeException.BadRequest("'" + name + "' is not available (status " + status + ")");
        }
    }
}
