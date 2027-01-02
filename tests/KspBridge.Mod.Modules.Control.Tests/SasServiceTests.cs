using KspBridge.Mod.Core;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Control.Tests
{
    [TestClass]
    public sealed class SasServiceTests
    {
        private static FakeSasVessel SasOff() => new FakeSasVessel
        {
            SasOn = false,
            AutopilotOn = false,
            StoredMode = VesselAutopilot.AutopilotMode.Prograde,
        };

        private static FakeSasVessel SasOn(VesselAutopilot.AutopilotMode mode) => new FakeSasVessel
        {
            SasOn = true,
            AutopilotOn = true,
            StoredMode = mode,
        };

        private static SasService Service(FakeSasVessel fake, bool planRunning = false, bool ready = true)
            => new SasService(
                new FreeControlEntry(
                    () => ready ? null : throw BridgeException.NotReady("flight scene is not ready"),
                    () => planRunning),
                vessel => fake);

        private static Dictionary<string, object> Set(SasService service, string json) => service.Set(Json.ParseObject(json));

        private static string ErrorCode(SasService service, string json)
            => Assert.ThrowsExactly<BridgeException>(() => Set(service, json)).Code;

        private static void AssertUntouched(FakeSasVessel fake)
        {
            Assert.AreEqual(0, fake.Reads);
            Assert.AreEqual(0, fake.Writes.Count);
        }

        // R01-R1 / R01-A1
        [TestMethod]
        [DataRow(false)]
        [DataRow(true)]
        public void On_WhenSasWasOff_TurnsSasOnInStabilityMode(bool autopilotStillOn)
        {
            FakeSasVessel fake = SasOff();
            fake.AutopilotOn = autopilotStillOn;

            Dictionary<string, object> response = Set(Service(fake), "{\"state\":\"on\"}");

            Assert.IsTrue(fake.SasOn);
            Assert.AreEqual(VesselAutopilot.AutopilotMode.StabilityAssist, fake.StoredMode);
            Assert.AreEqual(true, response["sas"]);
            Assert.AreEqual("stability", response["mode"]);
        }

        // R01-R1 / R01-A2
        [TestMethod]
        public void On_WhenSasWasOn_KeepsTheMode()
        {
            FakeSasVessel fake = SasOn(VesselAutopilot.AutopilotMode.Prograde);

            Dictionary<string, object> response = Set(Service(fake), "{\"state\":\"on\"}");

            Assert.IsTrue(fake.SasOn);
            Assert.AreEqual(VesselAutopilot.AutopilotMode.Prograde, fake.StoredMode);
            Assert.AreEqual(0, fake.Writes.Count);
            Assert.AreEqual(true, response["sas"]);
            Assert.AreEqual("prograde", response["mode"]);
        }

        // R01-R2 / R01-A3
        [TestMethod]
        [DataRow(false, "stability", VesselAutopilot.AutopilotMode.StabilityAssist)]
        [DataRow(false, "prograde", VesselAutopilot.AutopilotMode.Prograde)]
        [DataRow(false, "retrograde", VesselAutopilot.AutopilotMode.Retrograde)]
        [DataRow(false, "normal", VesselAutopilot.AutopilotMode.Normal)]
        [DataRow(false, "antinormal", VesselAutopilot.AutopilotMode.Antinormal)]
        [DataRow(false, "radial_in", VesselAutopilot.AutopilotMode.RadialOut)]
        [DataRow(false, "radial_out", VesselAutopilot.AutopilotMode.RadialIn)]
        [DataRow(false, "target", VesselAutopilot.AutopilotMode.Target)]
        [DataRow(false, "anti_target", VesselAutopilot.AutopilotMode.AntiTarget)]
        [DataRow(false, "maneuver", VesselAutopilot.AutopilotMode.Maneuver)]
        [DataRow(true, "stability", VesselAutopilot.AutopilotMode.StabilityAssist)]
        [DataRow(true, "prograde", VesselAutopilot.AutopilotMode.Prograde)]
        [DataRow(true, "retrograde", VesselAutopilot.AutopilotMode.Retrograde)]
        [DataRow(true, "normal", VesselAutopilot.AutopilotMode.Normal)]
        [DataRow(true, "antinormal", VesselAutopilot.AutopilotMode.Antinormal)]
        [DataRow(true, "radial_in", VesselAutopilot.AutopilotMode.RadialOut)]
        [DataRow(true, "radial_out", VesselAutopilot.AutopilotMode.RadialIn)]
        [DataRow(true, "target", VesselAutopilot.AutopilotMode.Target)]
        [DataRow(true, "anti_target", VesselAutopilot.AutopilotMode.AntiTarget)]
        [DataRow(true, "maneuver", VesselAutopilot.AutopilotMode.Maneuver)]
        public void On_WithAMode_SetsThatModeFromEitherStart(bool sasWasOn, string name, VesselAutopilot.AutopilotMode expected)
        {
            foreach (FlightGlobals.SpeedDisplayModes reference in new[]
            {
                FlightGlobals.SpeedDisplayModes.Orbit,
                FlightGlobals.SpeedDisplayModes.Surface,
                FlightGlobals.SpeedDisplayModes.Target,
            })
            {
                FakeSasVessel fake = sasWasOn ? SasOn(VesselAutopilot.AutopilotMode.StabilityAssist) : SasOff();
                fake.ReferenceMode = reference;

                Dictionary<string, object> response = Set(Service(fake), "{\"state\":\"on\",\"mode\":\"" + name + "\"}");

                Assert.IsTrue(fake.SasOn);
                Assert.IsTrue(fake.AutopilotOn);
                Assert.AreEqual(expected, fake.StoredMode);
                Assert.AreEqual(true, response["sas"]);
                Assert.AreEqual(name, response["mode"]);

                Dictionary<string, object> repeated = Set(Service(fake), "{\"state\":\"on\"}");

                Assert.AreEqual(name, repeated["mode"]);
            }
        }

        // R01-R3 / R01-A5
        [TestMethod]
        [DataRow(true)]
        [DataRow(false)]
        public void Off_TurnsSasOff(bool sasWasOn)
        {
            FakeSasVessel fake = sasWasOn ? SasOn(VesselAutopilot.AutopilotMode.Prograde) : SasOff();

            Dictionary<string, object> response = Set(Service(fake), "{\"state\":\"off\"}");

            Assert.IsFalse(fake.SasOn);
            Assert.AreEqual(false, response["sas"]);
            Assert.IsNull(response["mode"]);
        }

        // R01-R4 / R01-A6
        [TestMethod]
        [DataRow(false, null)]
        [DataRow(true, null)]
        [DataRow(false, "prograde")]
        [DataRow(true, "prograde")]
        public void On_WhenSasCannotEngage_IsBadRequestAndChangesNothing(bool sasWasOn, string mode)
        {
            FakeSasVessel fake = sasWasOn ? SasOn(VesselAutopilot.AutopilotMode.Prograde) : SasOff();
            fake.CanEngage = false;
            string json = mode == null ? "{\"state\":\"on\"}" : "{\"state\":\"on\",\"mode\":\"" + mode + "\"}";

            Assert.AreEqual("bad_request", ErrorCode(Service(fake), json));

            Assert.AreEqual(sasWasOn, fake.SasOn);
            Assert.AreEqual(sasWasOn, fake.AutopilotOn);
            Assert.AreEqual(VesselAutopilot.AutopilotMode.Prograde, fake.StoredMode);
            Assert.AreEqual(0, fake.Writes.Count);
        }

        // R01-R5 / R01-A7
        [TestMethod]
        [DataRow(false, "target", VesselAutopilot.AutopilotMode.Target)]
        [DataRow(true, "target", VesselAutopilot.AutopilotMode.Target)]
        [DataRow(false, "anti_target", VesselAutopilot.AutopilotMode.AntiTarget)]
        [DataRow(true, "maneuver", VesselAutopilot.AutopilotMode.Maneuver)]
        [DataRow(false, "normal", VesselAutopilot.AutopilotMode.Normal)]
        [DataRow(true, "stability", VesselAutopilot.AutopilotMode.StabilityAssist)]
        public void On_WithAModeThatCannotBeSet_IsBadRequestAndChangesNothing(bool sasWasOn, string name, VesselAutopilot.AutopilotMode unusable)
        {
            FakeSasVessel fake = sasWasOn ? SasOn(VesselAutopilot.AutopilotMode.Prograde) : SasOff();
            fake.UsableModes.Remove(unusable);

            Assert.AreEqual("bad_request", ErrorCode(Service(fake), "{\"state\":\"on\",\"mode\":\"" + name + "\"}"));

            Assert.AreEqual(sasWasOn, fake.SasOn);
            Assert.AreEqual(sasWasOn, fake.AutopilotOn);
            Assert.AreEqual(VesselAutopilot.AutopilotMode.Prograde, fake.StoredMode);
            Assert.AreEqual(0, fake.Writes.Count);
        }

        // R01-R6 / R01-A8
        [TestMethod]
        [DataRow(FlightGlobals.SpeedDisplayModes.Orbit, "orbit")]
        [DataRow(FlightGlobals.SpeedDisplayModes.Surface, "surface")]
        [DataRow(FlightGlobals.SpeedDisplayModes.Target, "target")]
        public void On_AnswersSasModeAndTheReference(FlightGlobals.SpeedDisplayModes reference, string referenceName)
        {
            FakeSasVessel fake = SasOff();
            fake.ReferenceMode = reference;

            Dictionary<string, object> response = Set(Service(fake), "{\"state\":\"on\"}");

            Assert.AreEqual(3, response.Count);
            Assert.AreEqual(true, response["sas"]);
            Assert.AreEqual("stability", response["mode"]);
            Assert.AreEqual(referenceName, response["reference"]);
        }

        [TestMethod]
        public void Off_AnswersNullModeAndTheReference()
        {
            FakeSasVessel fake = SasOn(VesselAutopilot.AutopilotMode.Prograde);
            fake.ReferenceMode = FlightGlobals.SpeedDisplayModes.Surface;

            Dictionary<string, object> response = Set(Service(fake), "{\"state\":\"off\"}");

            Assert.AreEqual(3, response.Count);
            Assert.AreEqual(false, response["sas"]);
            Assert.IsTrue(response.ContainsKey("mode"));
            Assert.IsNull(response["mode"]);
            Assert.AreEqual("surface", response["reference"]);
        }

        // R01-R23: not_ready comes before reading the input and before any read or write of the vessel.
        [TestMethod]
        [DataRow("{\"state\":\"on\"}")]
        [DataRow("{\"state\":\"off\"}")]
        [DataRow("{\"state\":\"on\",\"mode\":\"prograde\"}")]
        [DataRow("{}")]
        [DataRow("{\"state\":\"toggle\"}")]
        [DataRow("{\"state\":\"on\",\"mode\":\"sideways\"}")]
        [DataRow("{\"state\":\"off\",\"mode\":\"prograde\"}")]
        public void NotReady_IsNotReadyForAnyInput_AlsoWhileAPlanRuns(string json)
        {
            FakeSasVessel fake = SasOff();
            fake.CanEngage = false;

            Assert.AreEqual("not_ready", ErrorCode(Service(fake, planRunning: true, ready: false), json));
            Assert.AreEqual("not_ready", ErrorCode(Service(fake, planRunning: false, ready: false), json));

            AssertUntouched(fake);
        }

        // R01-R24
        [TestMethod]
        [DataRow("{\"state\":\"on\"}")]
        [DataRow("{\"state\":\"off\"}")]
        [DataRow("{\"state\":\"on\",\"mode\":\"prograde\"}")]
        public void PlanRunning_IsBadRequestAndTouchesNothing(string json)
        {
            FakeSasVessel fake = SasOn(VesselAutopilot.AutopilotMode.Prograde);

            Assert.AreEqual("bad_request", ErrorCode(Service(fake, planRunning: true), json));

            AssertUntouched(fake);
            Assert.IsTrue(fake.SasOn);
            Assert.AreEqual(VesselAutopilot.AutopilotMode.Prograde, fake.StoredMode);
        }

        // D01_01: a JSON null is an input not given.
        [TestMethod]
        public void On_WithNullModeFromSasOff_EndsLikeTheModeLeftOut()
        {
            FakeSasVessel withNull = SasOff();
            FakeSasVessel without = SasOff();

            Dictionary<string, object> nullResponse = Set(Service(withNull), "{\"state\":\"on\",\"mode\":null}");
            Dictionary<string, object> plainResponse = Set(Service(without), "{\"state\":\"on\"}");

            Assert.IsTrue(withNull.SasOn);
            Assert.AreEqual(VesselAutopilot.AutopilotMode.StabilityAssist, withNull.StoredMode);
            Assert.AreEqual(without.SasOn, withNull.SasOn);
            Assert.AreEqual(without.StoredMode, withNull.StoredMode);
            CollectionAssert.AreEqual(without.Writes, withNull.Writes);
            Assert.AreEqual((string)plainResponse["mode"], (string)nullResponse["mode"]);
            Assert.AreEqual(plainResponse["sas"], nullResponse["sas"]);
            Assert.AreEqual(plainResponse["reference"], nullResponse["reference"]);
        }

        [TestMethod]
        public void On_WithNullModeFromSasOnPrograde_KeepsPrograde()
        {
            FakeSasVessel fake = SasOn(VesselAutopilot.AutopilotMode.Prograde);

            Dictionary<string, object> response = Set(Service(fake), "{\"state\":\"on\",\"mode\":null}");

            Assert.AreEqual(VesselAutopilot.AutopilotMode.Prograde, fake.StoredMode);
            Assert.AreEqual(0, fake.Writes.Count);
            Assert.AreEqual("prograde", response["mode"]);
        }

        [TestMethod]
        [DataRow(true)]
        [DataRow(false)]
        public void Off_WithNullMode_TurnsSasOff(bool sasWasOn)
        {
            FakeSasVessel fake = sasWasOn ? SasOn(VesselAutopilot.AutopilotMode.Prograde) : SasOff();

            Dictionary<string, object> response = Set(Service(fake), "{\"state\":\"off\",\"mode\":null}");

            Assert.IsFalse(fake.SasOn);
            Assert.AreEqual(false, response["sas"]);
        }
    }
}
