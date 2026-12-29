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
    }
}
