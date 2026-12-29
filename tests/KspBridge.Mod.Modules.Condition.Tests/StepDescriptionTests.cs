using KspBridge.Mod.Core;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System;

namespace KspBridge.Mod.Modules.Condition.Tests
{
    [TestClass]
    public sealed class StepDescriptionTests
    {
        [TestMethod]
        public void WaitUntil_SpeaksOfThePlanVessel()
        {
            string description = new WaitUntilStepType(new EventLog(() => 0)).Describe();

            StringAssert.Contains(description, "Wait until conditions on the plan's vessel hold.");
            StringAssert.Contains(description, "(the values get_flight gives for that vessel)");
            StringAssert.Contains(description, "when the plan's vessel no longer exists.");
            Assert.IsLessThan(0, description.IndexOf("active vessel", StringComparison.OrdinalIgnoreCase), description);
        }
    }
}
