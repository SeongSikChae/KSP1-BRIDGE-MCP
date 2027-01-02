using KspBridge.Mod.Core;
using Microsoft.VisualStudio.TestTools.UnitTesting;

namespace KspBridge.Mod.Modules.Maneuver.Tests
{
    [TestClass]
    public sealed class StepDescriptionTests
    {
        private const string ActiveOnly =
            "The plan's vessel must be the active vessel: when it is not, the step fails (step_failed), both at its start and " +
            "while it runs.";
        private const string RailsWarpFailure =
            "If the game is in rails time warp when this step is about to start, the step fails (step_failed) and changes " +
            "nothing: release the warp first (set_time_warp rate 1).";

        [TestMethod]
        public void ActiveOnlyStep_SaysThePlanVesselMustBeActive()
            => StringAssert.Contains(new ExecuteNodeStepType(new EventLog(() => 0)).Describe(), ActiveOnly);

        [TestMethod]
        public void ThrustSteps_DescribeTheRailsWarpFailure()
            => StringAssert.Contains(new ExecuteNodeStepType(new EventLog(() => 0)).Describe(), RailsWarpFailure);
    }
}
