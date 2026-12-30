using System.Collections.Generic;

namespace KspBridge.Mod.Core
{
    /// <summary>What one vessel is like when its physics is looked at.</summary>
    internal readonly struct VesselReading
    {
        public VesselReading(uint id, string name, bool loaded, bool packed, double? distanceM, double unpackDistanceM)
        {
            Id = id;
            Name = name;
            Loaded = loaded;
            Packed = packed;
            DistanceM = distanceM;
            UnpackDistanceM = unpackDistanceM;
        }

        /// <summary>persistentId.</summary>
        public uint Id { get; }

        public string Name { get; }

        public bool Loaded { get; }

        /// <summary>On rails.</summary>
        public bool Packed { get; }

        /// <summary>Distance to the active vessel (m); null when it is not known.</summary>
        public double? DistanceM { get; }

        /// <summary>The unpack distance of the vessel's own range for its situation (m).</summary>
        public double UnpackDistanceM { get; }
    }

    /// <summary>What can put a vessel on rails together with the active one.</summary>
    internal readonly struct RailsReading
    {
        public RailsReading(bool railsMode, double warpRate, double maxPhysicsRate, bool activePacked)
        {
            RailsMode = railsMode;
            WarpRate = warpRate;
            MaxPhysicsRate = maxPhysicsRate;
            ActivePacked = activePacked;
        }

        public bool RailsMode { get; }

        public double WarpRate { get; }

        public double MaxPhysicsRate { get; }

        public bool ActivePacked { get; }
    }

    /// <summary>
    /// Records the event physics_lost when a vessel that has had a plan leaves physics range while loaded, is unloaded, or is
    /// removed by the game while out of physics. Whether it has a plan now is not looked at.
    /// </summary>
    internal sealed class PhysicsLost
    {
        private readonly PlannedVessels planned;
        private readonly EventLog events;
        // A vessel without an entry is in range.
        private readonly Dictionary<uint, State> states = new Dictionary<uint, State>();

        public PhysicsLost(PlannedVessels planned, EventLog events)
        {
            this.planned = planned;
            this.events = events;
        }

        /// <summary>One vessel on one physics frame.</summary>
        public void Observe(in VesselReading vessel, in RailsReading rails)
        {
            if (!planned.Contains(vessel.Id))
                return;
            State now;
            if (!vessel.Loaded)
                now = State.Unloaded;
            else if (!vessel.Packed)
                now = State.InRange;
            else if (vessel.DistanceM is double distance && PhysicsRange.IsOutOfRange(vessel.Loaded, vessel.Packed,
                rails.RailsMode, rails.WarpRate, rails.MaxPhysicsRate, rails.ActivePacked, distance, vessel.UnpackDistanceM))
                now = State.OnRails;
            else
                return; // on rails, but not because of the distance alone: neither left nor back

            states.TryGetValue(vessel.Id, out State last);
            if (now == last)
                return;
            states[vessel.Id] = now;
            if (now == State.Unloaded)
                Record("unloaded", vessel);
            else if (now == State.OnRails && last == State.InRange)
                Record("on_rails", vessel);
        }

        /// <summary>The game is about to remove the vessel. Breaking up in physics is not recorded.</summary>
        public void Removed(in VesselReading vessel)
        {
            if (!planned.Contains(vessel.Id))
                return;
            states.Remove(vessel.Id);
            if (!vessel.Loaded || (vessel.Packed && vessel.DistanceM >= vessel.UnpackDistanceM))
                Record("removed", vessel);
        }

        /// <summary>Forgets what every vessel was like; for when the record of the vessels is emptied.</summary>
        public void Clear() => states.Clear();

        private void Record(string change, in VesselReading vessel)
            => events.Add("physics_lost", data: new Dictionary<string, object>
            {
                ["change"] = change,
                ["vessel_id"] = vessel.Id,
                ["vessel"] = vessel.Name,
                ["distance_m"] = vessel.DistanceM,
            });

        private enum State
        {
            InRange,
            OnRails,
            Unloaded,
        }
    }
}
