using KspBridge.Mod.Core;
using Microsoft.VisualStudio.TestTools.UnitTesting;

namespace KspBridge.Mod.Modules.Control.Tests
{
    [TestClass]
    public sealed class ThrottleRuleTests
    {
        [TestMethod]
        [DataRow(EndReasons.PlannerAbort, true)]
        [DataRow(EndReasons.StepFailed, true)]
        [DataRow(EndReasons.Timeout, true)]
        [DataRow(EndReasons.Reload, true)]
        [DataRow(EndReasons.PartLoss, true)]
        [DataRow(EndReasons.NoThrust, true)]
        [DataRow("overheat", true)]
        [DataRow("tumble", true)]
        [DataRow("flip", true)]
        [DataRow(EndReasons.VesselDestroyed, false)]
        [DataRow(EndReasons.Completed, false)]
        [DataRow(EndReasons.NewFlight, false)]
        [DataRow(EndReasons.SceneChange, false)]
        [DataRow(EndReasons.VesselChange, false)]
        [DataRow(EndReasons.OutOfRange, false)]
        [DataRow(EndReasons.Docked, false)]
        [DataRow(EndReasons.StartFailed, false)]
        public void CutsOnlyOnReasonsThatKeepTheVessel(string reason, bool expected)
        {
            Assert.AreEqual(expected, ThrottleRule.ShouldCut(reason, vesselPresent: true));
            Assert.IsFalse(ThrottleRule.ShouldCut(reason, vesselPresent: false));
        }
    }
}
