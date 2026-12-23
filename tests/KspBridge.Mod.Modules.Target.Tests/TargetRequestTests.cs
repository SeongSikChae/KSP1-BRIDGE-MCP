using KspBridge.Mod.Core;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Target.Tests
{
    [TestClass]
    public sealed class TargetRequestTests
    {
        private static TargetRequest Read(string json) => TargetRequest.Read(Json.ParseObject(json));

        [TestMethod]
        [DataRow("{}")]
        [DataRow("{\"vessel_id\":1,\"body\":\"Mun\"}")]
        [DataRow("{\"vessel_id\":1,\"part_id\":2,\"module_index\":0}")]
        [DataRow("{\"part_id\":2,\"module_index\":0,\"body\":\"Mun\"}")]
        [DataRow("{\"vessel_id\":1,\"part_id\":2}")]
        [DataRow("{\"body\":\"Mun\",\"module_index\":0}")]
        [DataRow("{\"part_id\":2}")]
        [DataRow("{\"module_index\":0}")]
        [DataRow("{\"name\":\"Mun\"}")]
        [DataRow("{\"body\":\"Mun\",\"name\":null}")]
        [DataRow("{\"vessel_id\":\"1\"}")]
        [DataRow("{\"vessel_id\":\"1e400\"}")]
        [DataRow("{\"vessel_id\":true}")]
        [DataRow("{\"vessel_id\":{}}")]
        [DataRow("{\"vessel_id\":[1]}")]
        [DataRow("{\"vessel_id\":1.5}")]
        [DataRow("{\"vessel_id\":-1}")]
        [DataRow("{\"vessel_id\":4294967296}")]
        [DataRow("{\"part_id\":\"2\",\"module_index\":0}")]
        [DataRow("{\"part_id\":2.5,\"module_index\":0}")]
        [DataRow("{\"part_id\":-1,\"module_index\":0}")]
        [DataRow("{\"part_id\":4294967296,\"module_index\":0}")]
        [DataRow("{\"part_id\":2,\"module_index\":\"0\"}")]
        [DataRow("{\"part_id\":2,\"module_index\":0.5}")]
        [DataRow("{\"part_id\":2,\"module_index\":-1}")]
        [DataRow("{\"body\":1}")]
        [DataRow("{\"body\":false}")]
        [DataRow("{\"body\":{}}")]
        [DataRow("{\"body\":[\"Mun\"]}")]
        [DataRow("{\"vessel_id\":null}")]
        [DataRow("{\"vessel_id\":null,\"part_id\":null,\"module_index\":null,\"body\":null}")]
        public void ArgumentsOutsideTheInputRules_AreBadRequestAndChangeNothing(string json)
        {
            FakeWorld world = new FakeWorld();
            TargetCommands commands = new TargetCommands(world, isPlanRunning: false);

            BridgeException error = Assert.ThrowsExactly<BridgeException>(() => commands.Set(Json.ParseObject(json)));

            Assert.AreEqual("bad_request", error.Code);
            Assert.IsEmpty(world.TargetChanges);
        }

        [TestMethod]
        [DataRow("{\"vessel_id\":0}", 0u)]
        [DataRow("{\"vessel_id\":4294967295,\"body\":null,\"part_id\":null}", 4294967295u)]
        public void VesselId_NamesAVessel(string json, uint vesselId)
        {
            Assert.AreEqual(vesselId, ((TargetRequest.ForVessel)Read(json)).VesselId);
        }

        [TestMethod]
        [DataRow("{\"part_id\":4294967295,\"module_index\":0}", 4294967295u, 0.0)]
        [DataRow("{\"part_id\":7,\"module_index\":3000000000,\"vessel_id\":null}", 7u, 3000000000.0)]
        public void PartIdWithModuleIndex_NamesAPort(string json, uint partId, double moduleIndex)
        {
            TargetRequest.ForPort port = (TargetRequest.ForPort)Read(json);

            Assert.AreEqual(partId, port.PartId);
            Assert.AreEqual(moduleIndex, port.ModuleIndex);
        }

        [TestMethod]
        public void Body_NamesABody()
        {
            Assert.AreEqual("Mun", ((TargetRequest.ForBody)Read("{\"body\":\"Mun\"}")).Name);
        }

        [TestMethod]
        public void NoArguments_AreBadRequest()
        {
            Assert.ThrowsExactly<BridgeException>(() => TargetRequest.Read(null));
            Assert.ThrowsExactly<BridgeException>(() => TargetRequest.Read(new Dictionary<string, object>()));
        }
    }
}
