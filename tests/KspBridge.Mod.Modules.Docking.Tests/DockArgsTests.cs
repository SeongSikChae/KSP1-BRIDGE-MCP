using KspBridge.Mod.Core;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Docking.Tests
{
    [TestClass]
    public sealed class DockArgsTests
    {
        private static DockArgs Read(string inputs) => DockArgs.Read(Json.ParseObject("{" + inputs + "}"));

        [TestMethod]
        public void Defaults_WhenOnlyThePortIsNamed_AndForNull()
        {
            DockArgs args = Read("\"part_id\":4294967295,\"module_index\":0,\"max_speed_mps\":null,\"final_speed_mps\":null");

            Assert.AreEqual(uint.MaxValue, args.PartId);
            Assert.AreEqual(0, args.ModuleIndex);
            Assert.AreEqual(1, args.MaxSpeedMps);
            Assert.AreEqual(0.2, args.FinalSpeedMps);
        }

        [TestMethod]
        public void AModuleNumberBeyondInt_PassesTheInputRules()
            => Assert.AreEqual(1e12, Read("\"part_id\":1,\"module_index\":1000000000000").ModuleIndex);

        [TestMethod]
        public void TheFinalSpeedMayEqualTheMaxSpeed()
            => Assert.AreEqual(0.1, Read("\"part_id\":1,\"module_index\":0,\"max_speed_mps\":0.1,\"final_speed_mps\":0.1")
                .FinalSpeedMps);

        [TestMethod]
        [DataRow("\"module_index\":0", DisplayName = "no part_id")]
        [DataRow("\"part_id\":1", DisplayName = "no module_index")]
        [DataRow("\"part_id\":null,\"module_index\":0", DisplayName = "part_id null")]
        [DataRow("\"part_id\":-1,\"module_index\":0", DisplayName = "negative part_id")]
        [DataRow("\"part_id\":4294967296,\"module_index\":0", DisplayName = "part_id too large")]
        [DataRow("\"part_id\":1.5,\"module_index\":0", DisplayName = "part_id not whole")]
        [DataRow("\"part_id\":\"1\",\"module_index\":0", DisplayName = "part_id a string")]
        [DataRow("\"part_id\":1,\"module_index\":-1", DisplayName = "negative module_index")]
        [DataRow("\"part_id\":1,\"module_index\":0.5", DisplayName = "module_index not whole")]
        [DataRow("\"part_id\":1,\"module_index\":0,\"max_speed_mps\":0", DisplayName = "max speed zero")]
        [DataRow("\"part_id\":1,\"module_index\":0,\"final_speed_mps\":0", DisplayName = "final speed zero")]
        [DataRow("\"part_id\":1,\"module_index\":0,\"final_speed_mps\":1.5", DisplayName = "final speed above the default max")]
        [DataRow("\"part_id\":1,\"module_index\":0,\"max_speed_mps\":0.1", DisplayName = "default final speed above max")]
        [DataRow("\"part_id\":1,\"module_index\":0,\"speed\":1", DisplayName = "unknown name")]
        public void BadInput_IsBadRequest(string inputs)
            => Assert.AreEqual("bad_request", Assert.ThrowsExactly<BridgeException>(() => Read(inputs)).Code);

        [TestMethod]
        public void NoInputs_IsBadRequest()
            => Assert.ThrowsExactly<BridgeException>(() => DockArgs.Read((Dictionary<string, object>)null));
    }
}
