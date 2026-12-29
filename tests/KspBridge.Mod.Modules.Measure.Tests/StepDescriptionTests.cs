using Microsoft.VisualStudio.TestTools.UnitTesting;

namespace KspBridge.Mod.Modules.Measure.Tests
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
            MeasureModule module = new MeasureModule();

            StringAssert.Contains(new MeasureStartStepType(module).Describe(), ActiveOnly);
            StringAssert.Contains(new MeasureStopStepType(module).Describe(), ActiveOnly);
        }
    }
}
