using KspBridge.Mod.Core;
using Microsoft.VisualStudio.TestTools.UnitTesting;

namespace KspBridge.Mod.Modules.Ascent.Tests
{
    [TestClass]
    public sealed class StepDescriptionTests
    {
        private const string PlansVessel = "Runs on the plan's vessel, also while it is not the active vessel.";
        private const string WarpOnlyWhenActive = "while the plan's vessel is the active one";
        private const string RailsWarpFailure =
            "If the game is in rails time warp when this step is about to start, the step fails (step_failed) and changes " +
            "nothing: release the warp first (set_time_warp rate 1).";

        [TestMethod]
        public void AscentSteps_RunOnThePlansVessel()
        {
            EventLog events = new EventLog(() => 0);
            string ascend = new AscendStepType(events).Describe();
            string circularize = new CircularizeStepType(events).Describe();

            foreach (string description in new[] { ascend, circularize })
            {
                StringAssert.Contains(description, PlansVessel);
                Assert.IsFalse(description.Contains("must be the active vessel"), description);
                Assert.IsFalse(description.Contains("there is no active vessel"), description);
            }
            StringAssert.Contains(ascend, "While the plan's vessel is the active one, plan it as ascend -> warp");
            StringAssert.Contains(circularize, WarpOnlyWhenActive + ", put a warp step before it");
        }

        [TestMethod]
        public void ThrustSteps_DescribeTheRailsWarpFailure()
        {
            EventLog events = new EventLog(() => 0);
            StringAssert.Contains(new AscendStepType(events).Describe(), RailsWarpFailure);
            StringAssert.Contains(new CircularizeStepType(events).Describe(), RailsWarpFailure);
        }
    }
}
