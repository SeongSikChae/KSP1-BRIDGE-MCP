using KspBridge.Mod.Core;
using KspBridge.Mod.Core.Tests;
using Microsoft.VisualStudio.TestTools.UnitTesting;

namespace KspBridge.Mod.Modules.Ascent.Tests
{
    [TestClass]
    public sealed class AscentActiveVesselTests
    {
        [TestMethod]
        [DataRow(AscendStepType.TypeName, "{\"apoapsis_m\":80000}")]
        [DataRow(CircularizeStepType.TypeName, "{}")]
        public void ActiveOnlySteps_OnAnotherVessel_FailWithoutBeginning(string type, string parameters)
        {
            EventLog events = new EventLog(() => 0);
            IStepType stepType = type == AscendStepType.TypeName
                ? new AscendStepType(events)
                : (IStepType)new CircularizeStepType(events);

            ActiveOnlyStepCheck.FailsOnAnotherVessel(stepType, parameters);
        }
    }
}
