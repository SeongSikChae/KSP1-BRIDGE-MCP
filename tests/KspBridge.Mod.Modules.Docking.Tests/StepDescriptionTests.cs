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

        [TestMethod]
        public void ActiveOnlyStep_SaysThePlanVesselMustBeActive()
        {
            StringAssert.Contains(new ApproachStepType(new EventLog(() => 0), context => null).Describe(), ActiveOnly);
            StringAssert.Contains(new DockStepType(context => null).Describe(), ActiveOnly);
        }
    }
}
