using UnityEngine;

namespace KspBridge.Mod.Core
{
    /// <summary>Gives <see cref="PhysicsLost"/> what the game says about the vessels that have had a plan.</summary>
    internal sealed class GamePhysicsLost
    {
        private readonly PlannedVessels planned;
        private readonly PhysicsLost lost;

        public GamePhysicsLost(PlannedVessels planned, PhysicsLost lost)
        {
            this.planned = planned;
            this.lost = lost;
        }

        public void Hook(Subscriptions subscriptions)
        {
            subscriptions.Add(GameEvents.onVesselWillDestroy, OnVesselWillDestroy);
            subscriptions.Add(GameEvents.onGameSceneLoadRequested, OnLoadRequested);
        }

        /// <summary>One physics frame.</summary>
        public void FixedUpdate()
        {
            if (FlightGlobals.fetch == null)
                return;
            Vessel active = FlightGlobals.ActiveVessel;
            foreach (Vessel vessel in FlightGlobals.Vessels)
            {
                if (vessel == null || vessel.state == Vessel.State.DEAD || !planned.Contains(vessel.persistentId))
                    continue;
                lost.Observe(Read(vessel, active), new RailsReading(TimeWarp.WarpMode == TimeWarp.Modes.HIGH,
                    TimeWarp.CurrentRate, TimeWarp.MaxPhysicsRate, active != null && active.packed));
            }
        }

        private void OnVesselWillDestroy(Vessel vessel)
        {
            if (vessel == null || !planned.Contains(vessel.persistentId))
                return;
            lost.Removed(Read(vessel, FlightGlobals.fetch != null ? FlightGlobals.ActiveVessel : null));
        }

        private void OnLoadRequested(GameScenes scene) => lost.Clear();

        private static VesselReading Read(Vessel vessel, Vessel active)
        {
            double? distance = active != null
                ? Vector3.Distance(vessel.transform.position, active.transform.position)
                : (double?)null;
            return new VesselReading(vessel.persistentId, vessel.GetDisplayName(), vessel.loaded, vessel.packed, distance,
                vessel.vesselRanges.GetSituationRanges(vessel.situation).unpack);
        }
    }
}
