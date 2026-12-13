using KSP.UI;
using KspBridge.Mod.Core;
using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Modules.Editor
{
    /// <summary>
    /// The editor's crew assignment: the game keeps it in the crew dialog's manifest (the one the game's launch button hands to the flight).
    /// Changes build a whole new manifest and install it the way the game's own EditorLogic.RefreshCrewAssignment does.
    /// </summary>
    public static class EditorCrew
    {
        public static object Describe(ShipConstruct ship) => Describe(ReadLayout(ship, out _));

        public static object Assign(ShipConstruct ship, uint partId, string crew, int? seat)
        {
            CrewLayout layout = ReadLayout(ship, out VesselCrewManifest manifest);
            ProtoCrewMember member = HighLogic.CurrentGame.CrewRoster[crew];
            CrewSeating.CheckCandidate(crew, member != null, member?.type.ToString(), member?.rosterStatus.ToString());
            CrewLayout changed = CrewSeating.Assign(layout, partId, crew, seat);
            return Apply(ship, layout, changed, manifest);
        }

        public static object Remove(ShipConstruct ship, string crew)
        {
            CrewLayout layout = ReadLayout(ship, out VesselCrewManifest manifest);
            CrewLayout changed = CrewSeating.Remove(layout, crew);
            return Apply(ship, layout, changed, manifest);
        }

        /// <summary>
        /// The layout before a structural edit that reloads the ship, to give back with <see cref="Restore"/>. A ship without crewable
        /// parts is an empty layout; null when the ship has some but the crew assignment cannot be read (then the game keeps none to
        /// protect either, and the caller does not give it to <see cref="Restore"/>, which does not take null: ShipEditor.Reload skips it).
        /// </summary>
        public static CrewLayout Capture(ShipConstruct ship) => TryReadLayout(ship, out _, out _);

        /// <summary>
        /// Called right after the game loaded the edited (or the original) ship: the parts that were in <paramref name="before"/>
        /// get their seats back and every other crewable part is empty (<see cref="CrewSeating.Carry"/>). Does nothing when the
        /// loaded ship has no crewable part or the crew assignment cannot be read, which is when the game makes no assignment either.
        /// </summary>
        public static void Restore(CrewLayout before)
        {
            ShipConstruct ship = EditorLogic.fetch.ship;
            CrewLayout loaded = TryReadLayout(ship, out VesselCrewManifest manifest, out _);
            if (loaded == null || manifest == null)
                return;
            CrewLayout carried = CrewSeating.Carry(before, loaded.Parts.Select(p => new CrewPartShape(p.Id, p.PartName, p.Seats.Count)));
            Install(loaded, carried, manifest);
        }

        /// <summary>The seats of every crewable part of the ship. A ship without one reads as an empty layout without asking the crew dialog.</summary>
        private static CrewLayout ReadLayout(ShipConstruct ship, out VesselCrewManifest manifest)
        {
            CrewLayout layout = TryReadLayout(ship, out manifest, out string notReady);
            if (layout == null)
                throw BridgeException.NotReady(notReady);
            return layout;
        }

        /// <summary>Like <see cref="ReadLayout"/>, but null (and why in <paramref name="notReady"/>) instead of not_ready.</summary>
        private static CrewLayout TryReadLayout(ShipConstruct ship, out VesselCrewManifest manifest, out string notReady)
        {
            manifest = null;
            notReady = null;
            List<Part> crewParts = ship.parts.Where(p => p.CrewCapacity >= 1).ToList();
            if (crewParts.Count == 0)
                return new CrewLayout(new CrewPartSeats[0]);

            manifest = CrewAssignmentDialog.Instance?.GetManifest();
            if (manifest == null)
            {
                notReady = "the editor crew assignment is not ready; poll get_status and retry";
                return null;
            }
            List<CrewPartSeats> parts = new List<CrewPartSeats>();
            foreach (Part part in crewParts)
            {
                PartCrewManifest seats = manifest.GetPartCrewManifest(part.craftID);
                if (seats == null)
                {
                    notReady = "the editor crew assignment has no entry for part " + part.craftID + " yet; retry shortly";
                    return null;
                }
                parts.Add(new CrewPartSeats(part.craftID, part.partInfo?.name, seats.partCrew.Select(name => string.IsNullOrEmpty(name) ? null : name)));
            }
            return new CrewLayout(parts);
        }

        private static object Apply(ShipConstruct ship, CrewLayout before, CrewLayout after, VesselCrewManifest manifest)
        {
            Install(before, after, manifest);
            return Describe(ReadLayout(ship, out _));
        }

        /// <summary>Makes <paramref name="after"/> the assignment of the editor when it differs from <paramref name="before"/>, the way the game's own RefreshCrewAssignment does.</summary>
        private static void Install(CrewLayout before, CrewLayout after, VesselCrewManifest manifest)
        {
            if (after.SameAs(before))
                return;
            KerbalRoster roster = HighLogic.CurrentGame.CrewRoster;
            VesselCrewManifest fresh = VesselCrewManifest.CloneOf(manifest, blank: true);
            foreach (CrewPartSeats part in after.Parts)
            {
                PartCrewManifest target = fresh.GetPartCrewManifest(part.Id);
                for (int seat = 0; seat < part.Seats.Count; seat++)
                {
                    if (part.Seats[seat] != null)
                        target.AddCrewToSeat(roster[part.Seats[seat]], seat);
                }
            }
            ShipConstruction.ShipManifest = fresh;
            CrewAssignmentDialog.Instance.RefreshCrewLists(fresh, false, false);
            GameEvents.onEditorShipCrewModified.Fire(fresh);
        }

        private static object Describe(CrewLayout layout)
        {
            KerbalRoster roster = HighLogic.CurrentGame.CrewRoster;
            HashSet<string> seated = new HashSet<string>(layout.Parts.SelectMany(p => p.Seats).Where(name => name != null));
            return new Dictionary<string, object>
            {
                ["parts"] = layout.Parts.Select(part => (object)new Dictionary<string, object>
                {
                    ["id"] = part.Id,
                    ["name"] = part.PartName,
                    ["seats"] = part.Seats.Select((name, seat) => (object)Seat(roster, seat, name)).ToList(),
                }).ToList(),
                ["available"] = Available(roster, seated),
            };
        }

        private static Dictionary<string, object> Seat(KerbalRoster roster, int seat, string name)
        {
            ProtoCrewMember member = name == null ? null : roster[name];
            return new Dictionary<string, object>
            {
                ["seat"] = seat,
                ["crew"] = name,
                ["trait"] = member?.trait,
                ["type"] = member?.type.ToString(),
            };
        }

        private static List<object> Available(KerbalRoster roster, HashSet<string> seated)
        {
            List<object> lines = new List<object>();
            foreach (ProtoCrewMember.KerbalType type in new[] { ProtoCrewMember.KerbalType.Crew, ProtoCrewMember.KerbalType.Tourist })
            {
                foreach (ProtoCrewMember member in roster.Kerbals(type, ProtoCrewMember.RosterStatus.Available))
                {
                    if (!seated.Contains(member.name))
                        lines.Add(new Dictionary<string, object> { ["name"] = member.name, ["trait"] = member.trait, ["type"] = type.ToString() });
                }
            }
            return lines;
        }
    }
}
