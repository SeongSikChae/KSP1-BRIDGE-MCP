using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Docking
{
    /// <summary>One side of two parts being joined, read while their vessels are still apart.</summary>
    internal readonly struct CoupledPart
    {
        public CoupledPart(uint vesselId, uint partId)
        {
            VesselId = vesselId;
            PartId = partId;
        }

        public uint VesselId { get; }
        public uint PartId { get; }
    }

    /// <summary>What can only be read of the two vessels before the game joins them.</summary>
    internal sealed class DockingValues
    {
        public DockingValues(string otherVesselName, double relativeSpeedMps)
        {
            OtherVesselName = otherVesselName;
            RelativeSpeedMps = relativeSpeedMps;
        }

        public string OtherVesselName { get; }

        /// <summary>The length of the difference of the two vessels' absolute velocities.</summary>
        public double RelativeSpeedMps { get; }
    }

    /// <summary>A docking port of the active vessel joined to one of another vessel.</summary>
    internal sealed class Docking
    {
        private readonly uint partId;
        private readonly uint otherPartId;
        private readonly uint otherVesselId;
        private readonly bool activeVesselChanged;

        /// <summary>Null when the vessels could not be read.</summary>
        private readonly DockingValues values;

        public Docking(uint partId, uint otherPartId, uint otherVesselId, bool activeVesselChanged, DockingValues values)
        {
            this.partId = partId;
            this.otherPartId = otherPartId;
            this.otherVesselId = otherVesselId;
            this.activeVesselChanged = activeVesselChanged;
            this.values = values;
        }

        public string Describe()
            => "the vessel docked to " + (values != null ? values.OtherVesselName : "vessel " + otherVesselId);

        /// <summary>The fields of the event docked; null when the vessels could not be read, as every field is required.</summary>
        public Dictionary<string, object> ToEvent()
            => values == null
                ? null
                : new Dictionary<string, object>
                {
                    ["part_id"] = partId,
                    ["other_part_id"] = otherPartId,
                    ["other_vessel_id"] = otherVesselId,
                    ["other_vessel"] = values.OtherVesselName,
                    ["relative_speed_mps"] = values.RelativeSpeedMps,
                    ["active_vessel_changed"] = activeVesselChanged,
                };
    }

    /// <summary>
    /// Matches the two game events of one docking: onVesselDocking, which names the two vessels, and onPartCouple, which names
    /// the two parts. Parts joined without the first (a grappling unit) are no docking.
    /// </summary>
    internal sealed class DockedPairing
    {
        /// <summary>The docking of the active vessel the game announced and has not joined yet.</summary>
        private Announcement announced;

        /// <param name="readValues">Reads the vessels, given the id of the one that is not active; null when it cannot.</param>
        public void Announce(uint activeVesselId, uint dockerVesselId, uint nodeVesselId, Func<uint, DockingValues> readValues)
        {
            announced = null;
            if (activeVesselId != dockerVesselId && activeVesselId != nodeVesselId)
                return;
            uint otherVesselId = activeVesselId == dockerVesselId ? nodeVesselId : dockerVesselId;
            announced = new Announcement(activeVesselId, otherVesselId, readValues(otherVesselId));
        }

        /// <summary>
        /// The docking these parts complete, or null. The game moves the docker side into the other vessel, so the active vessel
        /// changes when it is the <paramref name="from"/> side.
        /// </summary>
        public Docking Couple(CoupledPart from, CoupledPart to)
        {
            if (announced == null)
                return null;
            bool isActiveFrom = announced.Joins(from, to);
            if (!isActiveFrom && !announced.Joins(to, from))
                return null;
            CoupledPart own = isActiveFrom ? from : to;
            CoupledPart other = isActiveFrom ? to : from;
            Docking docking = new Docking(own.PartId, other.PartId, other.VesselId, isActiveFrom, announced.Values);
            announced = null;
            return docking;
        }

        private sealed class Announcement
        {
            private readonly uint activeVesselId;
            private readonly uint otherVesselId;

            public Announcement(uint activeVesselId, uint otherVesselId, DockingValues values)
            {
                this.activeVesselId = activeVesselId;
                this.otherVesselId = otherVesselId;
                Values = values;
            }

            public DockingValues Values { get; }

            public bool Joins(CoupledPart own, CoupledPart other)
                => own.VesselId == activeVesselId && other.VesselId == otherVesselId;
        }
    }
}
