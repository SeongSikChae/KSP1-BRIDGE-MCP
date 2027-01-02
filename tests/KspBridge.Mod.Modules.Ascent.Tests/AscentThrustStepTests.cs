using KspBridge.Mod.Core;
using KspBridge.Mod.Core.Tests;
using Microsoft.VisualStudio.TestTools.UnitTesting;

namespace KspBridge.Mod.Modules.Ascent.Tests
{
    [TestClass]
    public sealed class AscentThrustStepTests
    {
        [TestMethod]
        [DataRow(AscendStepType.TypeName, "{\"apoapsis_m\":80000}")]
        [DataRow(CircularizeStepType.TypeName, "{}")]
        public void AscentSteps_InRailsWarp_FailWithoutBeginning(string type, string parameters)
        {
            EventLog events = new EventLog(() => 0);
            IStepType stepType = type == AscendStepType.TypeName
                ? new AscendStepType(events)
                : (IStepType)new CircularizeStepType(events);

            ThrustStepCheck.FailsInRailsWarp(stepType, parameters);
        }
    }
}
