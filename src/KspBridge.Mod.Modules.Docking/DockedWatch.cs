using KspBridge.Mod.Core;
using KspBridge.Mod.Modules.Flight;
using KspBridge.Mod.Modules.Target;
using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Docking
{
    /// <summary>
    /// Ends the running plan when a docking port of the active vessel docks to another vessel, whatever step is running, and
    /// records the event docked. It ends the plan inside the game's coupling event: by the next physics frame the plan would
    /// already have ended with vessel_change when the docking changed the active vessel.
    /// </summary>
    internal sealed class DockedWatch : IPlanGuard
    {
        /// <summary>The plan end reason and the event type.</summary>
        public const string Docked = "docked";

        private readonly ICoordinator coordinator;
        private readonly EventLog events;
        private readonly Action<string> log;
        private readonly DockedPairing pairing = new DockedPairing();
        private int? planId;

        public DockedWatch(ICoordinator coordinator, EventLog events, Action<string> log)
        {
            this.coordinator = coordinator;
            this.events = events;
            this.log = log;
        }

        public IReadOnlyList<GuardOption> Options => Array.Empty<GuardOption>();

        public int Priority => 0;

        public void Start(int plan) => planId = plan;

        /// <summary>Never trips: the game events end the plan themselves.</summary>
        public GuardTrip Check(Func<string, bool> enabled) => null;

        public void Stop() => planId = null;

        public void Subscribe(Subscriptions subscriptions)
        {
            EventData<uint, uint>.OnEvent onVesselDocking = OnVesselDocking;
            GameEvents.onVesselDocking.Add(onVesselDocking);
            subscriptions.Add(() => GameEvents.onVesselDocking.Remove(onVesselDocking));
            subscriptions.Add<GameEvents.FromToAction<Part, Part>>(GameEvents.onPartCouple, OnPartCouple);
        }

        /// <summary>The game is about to dock two vessels.</summary>
        /// <param name="readValues">Reads the vessels, given the id of the one that is not active.</param>
        public void VesselsDocking(uint activeVesselId, uint dockerVesselId, uint nodeVesselId, Func<uint, DockingValues> readValues)
            => pairing.Announce(activeVesselId, dockerVesselId, nodeVesselId, otherVesselId =>
            {
                try
                {
                    return readValues(otherVesselId);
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
            Docking docking = pairing.Couple(from, to);
            if (docking == null || !coordinator.Running)
                return;
            Dictionary<string, object> data = docking.ToEvent();
            if (data != null)
                events.Add(Docked, planId, data);
            coordinator.Abort(Docked, docking.Describe());
        }

        private void OnVesselDocking(uint dockerVesselId, uint nodeVesselId) => KeepFromGame(() =>
        {
            Vessel active = FlightGlobals.ActiveVessel;
            if (active == null)
                return;
            VesselsDocking(active.persistentId, dockerVesselId, nodeVesselId,
                otherVesselId => ReadValues(active, otherVesselId));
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

        private static DockingValues ReadValues(Vessel active, uint otherVesselId)
        {
            foreach (Vessel other in FlightGlobals.Vessels)
            {
                if (other == null || other.persistentId != otherVesselId)
                    continue;
                Vec relativeVelocity = TargetAccess.AbsoluteVelocity(active) - TargetAccess.AbsoluteVelocity(other);
                return new DockingValues(other.GetDisplayName(), relativeVelocity.Length);
            }
            throw new InvalidOperationException("no vessel with id " + otherVesselId);
        }
    }
}
