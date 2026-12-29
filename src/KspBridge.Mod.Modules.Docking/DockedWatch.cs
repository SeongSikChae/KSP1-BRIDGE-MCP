using KspBridge.Mod.Core;
using KspBridge.Mod.Modules.Flight;
using KspBridge.Mod.Modules.Target;
using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Docking
{
    /// <summary>
    /// Ends the plans running on the two vessels of a docking, whatever step they run, and records the event docked for each. It
    /// ends them inside the game's coupling event: by the next physics frame a plan would already have ended with vessel_change
    /// when the docking changed the active vessel.
    /// </summary>
    internal sealed class DockedWatch
    {
        /// <summary>The plan end reason and the event type.</summary>
        public const string Docked = "docked";

        private readonly ICoordinator coordinator;
        private readonly EventLog events;
        private readonly Action<string> log;
        private readonly DockedPairing pairing = new DockedPairing();

        public DockedWatch(ICoordinator coordinator, EventLog events, Action<string> log)
        {
            this.coordinator = coordinator;
            this.events = events;
            this.log = log;
        }

        public void Subscribe(Subscriptions subscriptions)
        {
            EventData<uint, uint>.OnEvent onVesselDocking = OnVesselDocking;
            GameEvents.onVesselDocking.Add(onVesselDocking);
            subscriptions.Add(() => GameEvents.onVesselDocking.Remove(onVesselDocking));
            subscriptions.Add<GameEvents.FromToAction<Part, Part>>(GameEvents.onPartCouple, OnPartCouple);
        }

        /// <summary>The game is about to dock two vessels.</summary>
        /// <param name="readValues">Reads what a vessel (first id) sees of the one it docks to (second id).</param>
        public void VesselsDocking(uint activeVesselId, uint dockerVesselId, uint nodeVesselId,
            Func<uint, uint, DockingValues> readValues)
            => pairing.Announce(activeVesselId, dockerVesselId, nodeVesselId, (ownVesselId, otherVesselId) =>
            {
                try
                {
                    return readValues(ownVesselId, otherVesselId);
                }
                catch (Exception ex)
                {
                    // The docking still ends the plan, without its event.
                    log("docked: reading the vessels before they join failed: " + ex);
                    return null;
                }
            });

        /// <summary>The game is about to join two parts; their vessels are still apart.</summary>
        public void PartsCoupling(CoupledPart from, CoupledPart to)
        {
            foreach (Docking docking in pairing.Couple(from, to))
            {
                if (!(coordinator.RunningPlanOn(docking.VesselId) is int planId))
                    continue;
                Dictionary<string, object> data = docking.ToEvent();
                if (data != null)
                    events.Add(Docked, planId, data);
                coordinator.End(planId, Docked, docking.Describe());
            }
        }

        private void OnVesselDocking(uint dockerVesselId, uint nodeVesselId) => KeepFromGame(() =>
        {
            Vessel active = FlightGlobals.ActiveVessel;
            if (active == null)
                return;
            VesselsDocking(active.persistentId, dockerVesselId, nodeVesselId, ReadValues);
        });

        private void OnPartCouple(GameEvents.FromToAction<Part, Part> coupling)
            => KeepFromGame(() => PartsCoupling(Side(coupling.from), Side(coupling.to)));

        /// <summary>A game event handler never throws into the game.</summary>
        private void KeepFromGame(Action handle)
        {
            try
            {
                handle();
            }
            catch (Exception ex)
            {
                log("docked: handling a game event failed: " + ex);
            }
        }

        private static CoupledPart Side(Part part) => new CoupledPart(part.vessel.persistentId, part.persistentId);

        private static DockingValues ReadValues(uint ownVesselId, uint otherVesselId)
        {
            Vessel own = Find(ownVesselId);
            Vessel other = Find(otherVesselId);
            Vec relativeVelocity = TargetAccess.AbsoluteVelocity(own) - TargetAccess.AbsoluteVelocity(other);
            return new DockingValues(other.GetDisplayName(), relativeVelocity.Length);
        }

        private static Vessel Find(uint vesselId)
        {
            foreach (Vessel vessel in FlightGlobals.Vessels)
            {
                if (vessel != null && vessel.persistentId == vesselId)
                    return vessel;
            }
            throw new InvalidOperationException("no vessel with id " + vesselId);
        }
    }
}
