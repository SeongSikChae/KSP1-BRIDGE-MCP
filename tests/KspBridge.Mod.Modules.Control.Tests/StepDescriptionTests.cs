using KspBridge.Mod.Core;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System;

namespace KspBridge.Mod.Modules.Control.Tests
{
    [TestClass]
    public sealed class StepDescriptionTests
    {
        private const string StageCooldown =
            "(only on the active vessel, where it cools down for about 0.6 s after each stage, so put a wait between two stage " +
            "steps there; a vessel that is not active has no cooldown)";

        [TestMethod]
        public void ControlSteps_SpeakOfThePlanVessel()
        {
            EventLog events = new EventLog(() => 0);
            string throttle = new ThrottleStepType(events).Describe();
            string stage = new StageStepType(events).Describe();
            string actionGroup = new ActionGroupStepType(events).Describe();
            string attitude = new AttitudeStepType().Describe();
            string attitudeOff = new AttitudeOffStepType().Describe();

            StringAssert.Contains(throttle, "Set the throttle of the plan's vessel to params.value (0..1, required).");
            StringAssert.Contains(throttle, "when the plan's vessel no longer exists or is not controllable");
            StringAssert.Contains(stage,
                "Activate the next stage of the plan's vessel (stage.next of get_flight for that vessel).");
            StringAssert.Contains(stage, "when the game refuses staging " + StageCooldown);
            StringAssert.Contains(stage, "or when the plan's vessel no longer exists.");
            StringAssert.Contains(actionGroup, "or when the plan's vessel no longer exists.");
            StringAssert.Contains(attitude, "when the plan's vessel no longer exists or is not controllable");

            foreach (string description in new[] { stage.Replace(StageCooldown, ""), throttle, actionGroup, attitude, attitudeOff })
                Assert.IsLessThan(0, description.IndexOf("active vessel", StringComparison.OrdinalIgnoreCase), description);
        }

        [TestMethod]
        public void PhysicsSteps_DescribeTheRailsWaitAndFailure()
        {
            EventLog events = new EventLog(() => 0);
            string throttle = new ThrottleStepType(events).Describe();
            string stage = new StageStepType(events).Describe();
            string actionGroup = new ActionGroupStepType(events).Describe();
            const string OnlySplittingGroups = "apply only to a group that has a part action splitting the vessel";
            const string OtherGroups = "other groups run at once";

            foreach (string description in new[] { throttle, stage, actionGroup })
            {
                StringAssert.Contains(description,
                    "While the plan's vessel is on rails (get_flight time_warp.on_rails) this step does not start");
                StringAssert.Contains(description, "timeout_s not counted");
                StringAssert.Contains(description, "During rails time warp the step fails instead (step_failed)");
                StringAssert.Contains(description, "set_time_warp rate 1");
            }
            StringAssert.Contains(actionGroup, OnlySplittingGroups);
            StringAssert.Contains(actionGroup, OtherGroups);
            foreach (string description in new[] { throttle, stage })
            {
                Assert.IsLessThan(0, description.IndexOf(OnlySplittingGroups, StringComparison.Ordinal), description);
                Assert.IsLessThan(0, description.IndexOf(OtherGroups, StringComparison.Ordinal), description);
            }
        }
    }
}
