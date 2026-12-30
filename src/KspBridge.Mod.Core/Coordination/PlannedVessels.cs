using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Core
{
    /// <summary>Where the physics range of a vessel that has had a plan is written.</summary>
    public interface IPlanRanges
    {
        void Extend(IPlanVessel vessel);
    }

    /// <summary>
    /// The vessels that have had a running or waiting plan in this flight, counted by persistentId. A vessel stays after its
    /// plan ends; the record is emptied when a scene load is requested.
    /// </summary>
    public sealed class PlannedVessels
    {
        private readonly HashSet<uint> ids = new HashSet<uint>();
        private readonly IPlanRanges ranges;

        public PlannedVessels(IPlanRanges ranges = null) => this.ranges = ranges;

        public void Add(IPlanVessel vessel)
        {
            // Written at once: the game unloads a vessel that has just split off far away on the next render frame.
            if (ids.Add(vessel.Id))
                ranges?.Extend(vessel);
        }

        public bool Contains(uint vesselId) => ids.Contains(vesselId);

        public IReadOnlyCollection<uint> Ids => ids;

        public void Clear() => ids.Clear();

        /// <summary>The record in the form <see cref="Restore"/> takes after a JSON round trip.</summary>
        public List<object> Snapshot() => ids.Select(id => (object)id).ToList();

        public void Restore(List<object> snapshot)
        {
            if (snapshot == null)
                return;
            foreach (object id in snapshot)
            {
                if (id is double number)
                    ids.Add((uint)number);
            }
        }
    }
}
