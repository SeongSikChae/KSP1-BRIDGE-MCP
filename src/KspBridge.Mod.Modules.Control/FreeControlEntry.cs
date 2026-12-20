using KspBridge.Mod.Core;
using System;

namespace KspBridge.Mod.Modules.Control
{
    /// <summary>
    /// What set_sas, set_rcs and set_time_warp pass before they read their input: the vessel must be readable (not_ready comes
    /// from the ready check) and no plan may be running (bad_request).
    /// </summary>
    public sealed class FreeControlEntry
    {
        private readonly Func<Vessel> requireReadyVessel;
        private readonly Func<bool> planRunning;

        public FreeControlEntry(Func<Vessel> requireReadyVessel, Func<bool> planRunning)
        {
            this.requireReadyVessel = requireReadyVessel;
            this.planRunning = planRunning;
        }

        /// <summary>The active vessel; throws not_ready when the ready check fails, otherwise bad_request while a plan runs.</summary>
        public Vessel Enter()
        {
            Vessel vessel = requireReadyVessel();
            if (planRunning())
                throw BridgeException.BadRequest("a plan is running: the plan controls the vessel, so this tool is refused until the plan ends");
            return vessel;
        }
    }
}
