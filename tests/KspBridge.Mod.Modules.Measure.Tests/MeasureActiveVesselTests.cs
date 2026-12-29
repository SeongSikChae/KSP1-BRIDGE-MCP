using KspBridge.Mod.Core;
using KspBridge.Mod.Core.Tests;
using Microsoft.VisualStudio.TestTools.UnitTesting;

namespace KspBridge.Mod.Modules.Measure.Tests
{
    [TestClass]
    public sealed class MeasureActiveVesselTests
    {
        [TestMethod]
        [DataRow(MeasureStartStepType.TypeName)]
        [DataRow(MeasureStopStepType.TypeName)]
        public void ActiveOnlySteps_OnAnotherVessel_FailWithoutBeginning(string type)
        {
            IStepType stepType = type == MeasureStartStepType.TypeName
                ? new MeasureStartStepType(null)
                : (IStepType)new MeasureStopStepType(null);

            ActiveOnlyStepCheck.FailsOnAnotherVessel(stepType, "{}");
        }
    }
}
