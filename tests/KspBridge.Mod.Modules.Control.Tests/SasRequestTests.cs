using KspBridge.Mod.Core;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Control.Tests
{
    [TestClass]
    public sealed class SasRequestTests
    {
        private static SasRequest Read(string json) => SasRequest.Read(Json.ParseObject(json));

        private static void BadRequest(string json)
            => Assert.AreEqual("bad_request", Assert.ThrowsExactly<BridgeException>(() => Read(json)).Code);

        [TestMethod]
        [DataRow("stability", VesselAutopilot.AutopilotMode.StabilityAssist)]
        [DataRow("prograde", VesselAutopilot.AutopilotMode.Prograde)]
        [DataRow("retrograde", VesselAutopilot.AutopilotMode.Retrograde)]
        [DataRow("normal", VesselAutopilot.AutopilotMode.Normal)]
        [DataRow("antinormal", VesselAutopilot.AutopilotMode.Antinormal)]
        [DataRow("radial_in", VesselAutopilot.AutopilotMode.RadialIn)]
        [DataRow("radial_out", VesselAutopilot.AutopilotMode.RadialOut)]
        [DataRow("target", VesselAutopilot.AutopilotMode.Target)]
        [DataRow("anti_target", VesselAutopilot.AutopilotMode.AntiTarget)]
        [DataRow("maneuver", VesselAutopilot.AutopilotMode.Maneuver)]
        public void Read_OnWithAModeName_GivesThatMode(string name, VesselAutopilot.AutopilotMode expected)
        {
            SasRequest request = Read("{\"state\":\"on\",\"mode\":\"" + name + "\"}");

            Assert.IsTrue(request.TurnsOn);
            Assert.AreEqual(expected, request.Mode);
        }

        [TestMethod]
        public void ModeNames_AreTenDistinctNamesThatMapBack()
        {
            Assert.AreEqual(10, SasModeNames.Names.Count);
            HashSet<VesselAutopilot.AutopilotMode> modes = new HashSet<VesselAutopilot.AutopilotMode>();
            foreach (string name in SasModeNames.Names)
            {
                Assert.IsTrue(SasModeNames.TryGetMode(name, out VesselAutopilot.AutopilotMode mode));
                Assert.AreEqual(name, SasModeNames.NameOf(mode));
                modes.Add(mode);
            }
            Assert.AreEqual(10, modes.Count);
            Assert.AreEqual(Enum.GetValues(typeof(VesselAutopilot.AutopilotMode)).Length, modes.Count);
        }

        [TestMethod]
        public void Read_OnWithoutMode_HasNoMode()
        {
            SasRequest request = Read("{\"state\":\"on\"}");

            Assert.IsTrue(request.TurnsOn);
            Assert.IsNull(request.Mode);
        }

        [TestMethod]
        public void Read_Off_IsOffWithoutMode()
        {
            SasRequest request = Read("{\"state\":\"off\"}");

            Assert.IsFalse(request.TurnsOn);
            Assert.IsNull(request.Mode);
        }

        [TestMethod]
        [DataRow("{}")]
        [DataRow("{\"mode\":\"prograde\"}")]
        [DataRow("{\"state\":null}")]
        [DataRow("{\"state\":null,\"mode\":\"prograde\"}")]
        [DataRow("{\"state\":\"ON\"}")]
        [DataRow("{\"state\":\"toggle\"}")]
        [DataRow("{\"state\":true}")]
        [DataRow("{\"state\":1}")]
        public void Read_StateMissingOrNotOnOff_IsBadRequest(string json) => BadRequest(json);

        [TestMethod]
        [DataRow("{\"state\":\"on\",\"mode\":\"Prograde\"}")]
        [DataRow("{\"state\":\"on\",\"mode\":\"radial\"}")]
        [DataRow("{\"state\":\"on\",\"mode\":\"\"}")]
        [DataRow("{\"state\":\"on\",\"mode\":1}")]
        public void Read_ModeNotInTheTable_IsBadRequest(string json) => BadRequest(json);

        [TestMethod]
        [DataRow("{\"state\":\"off\",\"mode\":\"prograde\"}")]
        [DataRow("{\"state\":\"off\",\"mode\":\"stability\"}")]
        public void Read_OffTogetherWithMode_IsBadRequest(string json) => BadRequest(json);

        [TestMethod]
        public void Read_OnWithNullMode_ReadsLikeTheModeLeftOut()
        {
            SasRequest withNull = Read("{\"state\":\"on\",\"mode\":null}");
            SasRequest without = Read("{\"state\":\"on\"}");

            Assert.AreEqual(without.TurnsOn, withNull.TurnsOn);
            Assert.AreEqual(without.Mode, withNull.Mode);
            Assert.IsNull(withNull.Mode);
        }

        [TestMethod]
        public void Read_OffWithNullMode_IsOffAndNotRejected()
        {
            SasRequest request = Read("{\"state\":\"off\",\"mode\":null}");

            Assert.IsFalse(request.TurnsOn);
            Assert.IsNull(request.Mode);
        }
    }
}
