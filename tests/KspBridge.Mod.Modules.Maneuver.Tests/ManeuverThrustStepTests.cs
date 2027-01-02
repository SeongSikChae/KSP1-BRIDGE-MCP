using KspBridge.Mod.Core;
using KspBridge.Mod.Core.Tests;
using Microsoft.VisualStudio.TestTools.UnitTesting;

namespace KspBridge.Mod.Modules.Maneuver.Tests
{
    [TestClass]
    public sealed class ManeuverThrustStepTests
    {
        [TestMethod]
        public void ExecuteNode_InRailsWarp_FailsWithoutBeginning()
            => ThrustStepCheck.FailsInRailsWarp(new ExecuteNodeStepType(new EventLog(() => 0)), "{}");
    }
}
