using KspBridge.Mod.Core;
using KspBridge.Mod.Core.Tests;
using Microsoft.VisualStudio.TestTools.UnitTesting;

namespace KspBridge.Mod.Modules.Warp.Tests
{
    [TestClass]
    public sealed class WarpActiveVesselTests
    {
        [TestMethod]
        [DataRow("{\"to\":\"node\"}")]
        [DataRow("{\"seconds\":10}")]
        public void Warp_OnAnotherVessel_FailsWithoutBeginning(string parameters)
            => ActiveOnlyStepCheck.FailsOnAnotherVessel(new WarpStepType(new EventLog(() => 0)), parameters);
    }
}
