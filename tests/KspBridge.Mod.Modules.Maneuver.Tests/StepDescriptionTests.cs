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

        [TestMethod]
        public void ActiveOnlyStep_SaysThePlanVesselMustBeActive()
            => StringAssert.Contains(new ExecuteNodeStepType(new EventLog(() => 0)).Describe(), ActiveOnly);
    }
}
