using KspBridge.Mod.Core;

namespace KspBridge.Mod.Modules.Control
{
    /// <summary>When a plan that set the throttle leaves it at 0 (D005, D006).</summary>
    internal static class ThrottleRule
    {
        /// <summary>
        /// The plan did not complete and its vessel is still there: abort, step failure, timeout, reload, part loss, no thrust,
        /// overheat, tumble or flip. A scene change, a new flight, a vessel change, a destroyed vessel, docked, out_of_range and
        /// start_failed leave the throttle alone. overheat, tumble and flip are reasons of the monitor module, not of the core, so
        /// they are written as text here.
        /// </summary>
        public static bool ShouldCut(string endReason, bool vesselPresent)
        {
            if (!vesselPresent)
                return false;
            switch (endReason)
            {
                case EndReasons.PlannerAbort:
                case EndReasons.StepFailed:
                case EndReasons.Timeout:
                case EndReasons.Reload:
                case EndReasons.PartLoss:
                case EndReasons.NoThrust:
                case "overheat":
                case "tumble":
                case "flip":
                    return true;
                default:
                    return false;
            }
        }
    }
}
