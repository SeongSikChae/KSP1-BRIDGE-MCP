using System.Runtime.CompilerServices;
using UnityEngine;

namespace KspBridge.Mod.Core
{
    /// <summary>The plan vessels read from the game.</summary>
    internal sealed class GamePlanWorld : IPlanWorld
    {
        private readonly ConditionalWeakTable<Vessel, GamePlanVessel> vessels = new ConditionalWeakTable<Vessel, GamePlanVessel>();

        public IPlanVessel Active
        {
            get
            {
                if (FlightGlobals.fetch == null)
                    return null;
                // The game can keep a destroyed vessel active, and it must stay the same plan vessel.
                Vessel active = FlightGlobals.ActiveVessel;
                return ReferenceEquals(active, null) ? null : Wrap(active);
            }
        }

        public IPlanVessel FindByPart(uint partId)
        {
            // A part that has died stays in the game's lookup until its object is destroyed.
            if (!FlightGlobals.FindLoadedPart(partId, out Part part) || part == null || part.State == PartStates.DEAD || part.vessel == null)
                return null;
            return Wrap(part.vessel);
        }

        public bool RailsWarp => TimeWarp.WarpMode == TimeWarp.Modes.HIGH && TimeWarp.CurrentRate > TimeWarp.MaxPhysicsRate;

        private GamePlanVessel Wrap(Vessel vessel) => vessels.GetValue(vessel, v => new GamePlanVessel(v));

        private sealed class GamePlanVessel : IPlanVessel
        {
            private readonly Vessel vessel;
            private uint id;
            private string name;

            public GamePlanVessel(Vessel vessel)
            {
                this.vessel = vessel;
                id = vessel.persistentId;
                name = vessel.GetDisplayName();
            }

            public uint Id
            {
                get
                {
                    if (vessel != null)
                        id = vessel.persistentId;
                    return id;
                }
            }

            public string Name
            {
                get
                {
                    if (vessel != null)
                        name = vessel.GetDisplayName();
                    return name;
                }
            }

            public Vessel Vessel => vessel != null ? vessel : null;

            public bool Controllable => vessel != null && vessel.IsControllable;

            public bool OnRails => vessel != null && vessel.packed;

            public double? OutOfRangeDistanceM
            {
                get
                {
                    if (vessel == null || vessel.state == Vessel.State.DEAD)
                        return null;
                    Vessel active = FlightGlobals.fetch != null ? FlightGlobals.ActiveVessel : null;
                    if (active == null || ReferenceEquals(active, vessel))
                        return null;
                    double distance = Vector3.Distance(vessel.transform.position, active.transform.position);
                    bool outOfRange = PhysicsRange.IsOutOfRange(vessel.loaded, vessel.packed,
                        TimeWarp.WarpMode == TimeWarp.Modes.HIGH, TimeWarp.CurrentRate, TimeWarp.MaxPhysicsRate, active.packed,
                        distance, vessel.vesselRanges.GetSituationRanges(vessel.situation).unpack);
                    return outOfRange ? distance : (double?)null;
                }
            }
        }
    }
}
