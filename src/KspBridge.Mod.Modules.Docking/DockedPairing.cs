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

    /// <summary>One vessel's side of a docking: its port joined to the port of the other vessel.</summary>
    internal sealed class Docking
    {
        private readonly uint partId;
        private readonly uint otherPartId;
        private readonly uint otherVesselId;
        private readonly bool activeVesselChanged;

        /// <summary>Null when the vessels could not be read.</summary>
        private readonly DockingValues values;

        public Docking(CoupledPart own, CoupledPart other, bool activeVesselChanged, DockingValues values)
        {
            VesselId = own.VesselId;
            partId = own.PartId;
            otherPartId = other.PartId;
            otherVesselId = other.VesselId;
            this.activeVesselChanged = activeVesselChanged;
            this.values = values;
        }

        /// <summary>The vessel this side is, before the two are joined.</summary>
        public uint VesselId { get; }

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
        private static readonly IReadOnlyList<Docking> NoDocking = new Docking[0];

        /// <summary>The docking the game announced and has not joined yet.</summary>
        private Announcement announced;

        /// <param name="readValues">
        /// Reads what a vessel (first id) sees of the one it docks to (second id); null when it cannot.
        /// </param>
        public void Announce(uint activeVesselId, uint dockerVesselId, uint nodeVesselId,
            Func<uint, uint, DockingValues> readValues)
        {
            announced = new Announcement(dockerVesselId, nodeVesselId, activeVesselId == dockerVesselId,
                readValues(dockerVesselId, nodeVesselId), readValues(nodeVesselId, dockerVesselId));
        }

        /// <summary>
        /// The two sides of the docking these parts complete, or none. The game moves the docker side into the other vessel, so
        /// the active vessel changes when it was the docker vessel.
        /// </summary>
        public IReadOnlyList<Docking> Couple(CoupledPart from, CoupledPart to)
        {
            if (announced == null)
                return NoDocking;
            bool isDockerFrom = announced.Joins(from, to);
            if (!isDockerFrom && !announced.Joins(to, from))
                return NoDocking;
            IReadOnlyList<Docking> sides = isDockerFrom ? announced.Sides(from, to) : announced.Sides(to, from);
            announced = null;
            return sides;
        }

        private sealed class Announcement
        {
            private readonly uint dockerVesselId;
            private readonly uint nodeVesselId;
            private readonly bool activeVesselChanged;
            private readonly DockingValues dockerValues;
            private readonly DockingValues nodeValues;

            public Announcement(uint dockerVesselId, uint nodeVesselId, bool activeVesselChanged, DockingValues dockerValues,
                DockingValues nodeValues)
            {
                this.dockerVesselId = dockerVesselId;
                this.nodeVesselId = nodeVesselId;
                this.activeVesselChanged = activeVesselChanged;
                this.dockerValues = dockerValues;
                this.nodeValues = nodeValues;
            }

            public bool Joins(CoupledPart docker, CoupledPart node)
                => docker.VesselId == dockerVesselId && node.VesselId == nodeVesselId;

            public IReadOnlyList<Docking> Sides(CoupledPart docker, CoupledPart node) => new[]
            {
                new Docking(docker, node, activeVesselChanged, dockerValues),
                new Docking(node, docker, activeVesselChanged, nodeValues),
            };
        }
    }
}
