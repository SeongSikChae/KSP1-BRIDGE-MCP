using KspBridge.Mod.Core;
using Microsoft.VisualStudio.TestTools.UnitTesting;

namespace KspBridge.Mod.Modules.Docking.Tests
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
        {
            StringAssert.Contains(new ApproachStepType(new EventLog(() => 0), context => null).Describe(), ActiveOnly);
            StringAssert.Contains(new DockStepType(context => null).Describe(), ActiveOnly);
        }

        [TestMethod]
        public void ThrustSteps_DescribeTheRailsWarpFailure()
        {
            StringAssert.Contains(new ApproachStepType(new EventLog(() => 0), context => null).Describe(), RailsWarpFailure);
            StringAssert.Contains(new DockStepType(context => null).Describe(), RailsWarpFailure);
        }

        [TestMethod]
        public void Dock_DescribesThePhysicsWarpFailure()
        {
            StringAssert.Contains(new DockStepType(context => null).Describe(),
                "It fails that way too in physics time warp while the target vessel is on rails, because the warp keeps it " +
                "there: release the warp first (set_time_warp rate 1).");
        }
    }
}
