using KspBridge.Mod.Core;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Control
{
    /// <summary>Writes the throttle as the player would and sets it to 0 when a plan ends badly (D001, D005, D006).</summary>
    public static class ThrottleControl
    {
        /// <summary>Key of the plan end action; one per plan, whichever step registers it first.</summary>
        public const string EndKey = "throttle_cut";

        /// <summary>
        /// FlightInputHandler.state is what the game carries from frame to frame for the active vessel (the full/cut throttle keys
        /// write it too), so only that vessel's value goes there; ctrlState is what the vessel uses, until the game copies the state
        /// over when it is the active one.
        /// </summary>
        public static void Write(Vessel vessel, double value)
        {
            if (FlightGlobals.fetch != null && vessel == FlightGlobals.ActiveVessel)
                FlightInputHandler.state.mainThrottle = (float)value;
            vessel.ctrlState.mainThrottle = (float)value;
        }

        /// <summary>
        /// Registers the end action of <paramref name="plan"/>: when it ends by a reason ThrottleRule cuts for, the throttle of the
        /// vessel the plan is on then goes to 0 (event throttle_cut of the plan <paramref name="planId"/> with the reason and the
        /// value before).
        /// </summary>
        public static void CutAtEnd(IPlanScope plan, EventLog events, int planId)
            => plan.AtEnd(EndKey, reason => Cut(plan, reason, events, planId));

        private static void Cut(IPlanScope plan, string reason, EventLog events, int planId)
        {
            Vessel vessel = plan.Vessel;
            if (!ThrottleRule.ShouldCut(reason, vessel != null))
                return;
            double from = vessel.ctrlState.mainThrottle;
            Write(vessel, 0);
            events.Add(EndKey, planId, new Dictionary<string, object> { ["reason"] = reason, ["from"] = from });
        }
    }
}
