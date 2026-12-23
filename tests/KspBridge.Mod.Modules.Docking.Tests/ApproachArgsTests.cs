using KspBridge.Mod.Core;
using Microsoft.VisualStudio.TestTools.UnitTesting;

namespace KspBridge.Mod.Modules.Docking.Tests
{
    [TestClass]
    public sealed class ApproachArgsTests
    {
        private static ApproachArgs Read(string json) => ApproachArgs.Read(Json.ParseObject(json));

        [TestMethod]
        [DataRow("{}")]
        [DataRow("{\"distance_m\":null,\"max_speed_mps\":null}")]
        public void NotGiven_IsTheDefault(string json)
        {
            ApproachArgs args = Read(json);

            Assert.AreEqual(50, args.DistanceM);
            Assert.AreEqual(5, args.MaxSpeedMps);
        }

        [TestMethod]
        [DataRow(double.PositiveInfinity)]
        [DataRow(double.NaN)]
        public void NotFinite_IsBadRequest(double value)
        {
            BridgeException error = Assert.ThrowsExactly<BridgeException>(
                () => ApproachArgs.Read(new System.Collections.Generic.Dictionary<string, object> { ["distance_m"] = value }));

            Assert.AreEqual("bad_request", error.Code);
        }

        [TestMethod]
        public void Given_IsUsed()
        {
            ApproachArgs args = Read("{\"distance_m\":0.5,\"max_speed_mps\":12}");

            Assert.AreEqual(0.5, args.DistanceM);
            Assert.AreEqual(12, args.MaxSpeedMps);
        }

        [TestMethod]
        [DataRow("{\"distance_m\":0}")]
        [DataRow("{\"distance_m\":-1}")]
        [DataRow("{\"distance_m\":\"50\"}")]
        [DataRow("{\"max_speed_mps\":0}")]
        [DataRow("{\"max_speed_mps\":true}")]
        [DataRow("{\"max_speed_mps\":-0.1}")]
        [DataRow("{\"speed\":1}")]
        public void BadInput_IsBadRequest(string json)
        {
            BridgeException error = Assert.ThrowsExactly<BridgeException>(() => Read(json));

            Assert.AreEqual("bad_request", error.Code);
        }
    }
}
