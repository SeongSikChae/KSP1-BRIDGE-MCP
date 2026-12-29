using System;
using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Core
{
    /// <summary>
    /// Realtime control: while plans run, hooks the OnFlyByWire of each running plan's vessel and lets that plan's hold and
    /// then its running step write FlightCtrlState every physics frame. Detached when the plan ends, leaves the vessel, or the
    /// generation stops, so no control input outlives the plan or a reload.
    /// </summary>
    public sealed class Controller
    {
        private readonly Coordinator coordinator;
        private readonly Dictionary<IPlanVessel, Hook> hooks = new Dictionary<IPlanVessel, Hook>();

        public Controller(Coordinator coordinator)
        {
            this.coordinator = coordinator;
            coordinator.PlanStarted += Sync;
            coordinator.PlanEnded += _ => Sync();
        }

        public bool Attached => hooks.Count > 0;

        /// <summary>The vessel of the running plan with the smallest id; null when no plan runs.</summary>
        public string AttachedVessel => coordinator.ControlledVessels.FirstOrDefault()?.Name;

        /// <summary>Hooks exactly the vessels the running plans are on.</summary>
        public void Sync()
        {
            IReadOnlyList<IPlanVessel> controlled = coordinator.ControlledVessels;
            foreach (IPlanVessel left in hooks.Keys.Where(v => !controlled.Contains(v)).ToList())
                Unhook(left);
            foreach (IPlanVessel vessel in controlled)
            {
                Vessel game = vessel.Vessel;
                if (game == null || hooks.ContainsKey(vessel))
                    continue;
                Hook hook = new Hook(game, state => coordinator.Control(vessel, state));
                game.OnFlyByWire += hook.Handler;
                hooks.Add(vessel, hook);
            }
        }

        public void Detach()
        {
            foreach (IPlanVessel vessel in hooks.Keys.ToList())
                Unhook(vessel);
        }

        private void Unhook(IPlanVessel vessel)
        {
            Hook hook = hooks[vessel];
            hooks.Remove(vessel);
            try
            {
                hook.Vessel.OnFlyByWire -= hook.Handler;
            }
            catch (Exception)
            {
                // vessel already destroyed
            }
        }

        /// <summary>
        /// OnFlyByWire handlers from any KspBridge generation on loaded vessels. After a reload this must be 0
        /// (an old generation's handler left behind would keep steering).
        /// </summary>
        public static int CountBridgeHandlers()
        {
            if (FlightGlobals.fetch == null || FlightGlobals.VesselsLoaded == null)
                return 0;
            return FlightGlobals.VesselsLoaded
                .Where(v => v != null && v.OnFlyByWire != null)
                .SelectMany(v => v.OnFlyByWire.GetInvocationList())
                .Count(d => d.Method.DeclaringType != null
                            && d.Method.DeclaringType.Assembly.GetName().Name.StartsWith("KspBridge.", StringComparison.Ordinal));
        }

        /// <summary>A handler and the vessel object it was added to.</summary>
        private sealed class Hook
        {
            public Hook(Vessel vessel, FlightInputCallback handler)
            {
                Vessel = vessel;
                Handler = handler;
            }

            public Vessel Vessel { get; }

            public FlightInputCallback Handler { get; }
        }
    }
}
