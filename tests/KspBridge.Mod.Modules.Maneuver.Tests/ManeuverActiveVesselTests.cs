using KspBridge.Mod.Core;
using KspBridge.Mod.Core.Tests;
using Microsoft.VisualStudio.TestTools.UnitTesting;

namespace KspBridge.Mod.Modules.Maneuver.Tests
{
    [TestClass]
    public sealed class ManeuverActiveVesselTests
    {
        [TestMethod]
        public void ActiveOnlySteps_OnAnotherVessel_FailWithoutBeginning()
            => ActiveOnlyStepCheck.FailsOnAnotherVessel(new ExecuteNodeStepType(new EventLog(() => 0)), "{}");
    }
}
