using Microsoft.VisualStudio.TestTools.UnitTesting;
using System;
using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Modules.Parts.Tests
{
    /// <summary>The state and safety names that get_parts promises must exist in the game's enums.</summary>
    [TestClass]
    public sealed class ParachuteNamesTests
    {
        public static string[] StateNames() => Enum.GetNames(typeof(ModuleParachute.deploymentStates));

        public static string[] SafetyNames() => Enum.GetNames(typeof(ModuleParachute.deploymentSafeStates));

        [TestMethod]
        public void DeploymentStates_HaveTheFiveNamesOfTheContract()
        {
            IReadOnlyCollection<string> names = StateNames();
            foreach (string expected in new[] { "STOWED", "ACTIVE", "SEMIDEPLOYED", "DEPLOYED", "CUT" })
                Assert.IsTrue(names.Contains(expected), expected);
        }

        [TestMethod]
        public void DeploymentSafeStates_HaveTheFourNamesOfTheContract()
        {
            IReadOnlyCollection<string> names = SafetyNames();
            foreach (string expected in new[] { "SAFE", "RISKY", "UNSAFE", "NONE" })
                Assert.IsTrue(names.Contains(expected), expected);
        }
    }
}
