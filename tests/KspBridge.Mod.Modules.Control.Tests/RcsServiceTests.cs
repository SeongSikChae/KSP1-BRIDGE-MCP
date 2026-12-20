using KspBridge.Mod.Core;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Control.Tests
{
    [TestClass]
    public sealed class RcsServiceTests
    {
        private const string Forward5 = "\"translation\":{\"z\":1,\"duration_s\":5}";

        private double ut;
        private double clockStep;
        private int clockReads;
        private TranslationHolder holder;
        private Vessel active;
        private FakeRcsVessel fake;
        private bool planRunning;
        private bool ready;

        [TestInitialize]
        public void Init()
        {
            ut = 100;
            clockStep = 0;
            clockReads = 0;
            ready = true;
            planRunning = false;
            holder = new TranslationHolder(() => ut);
            active = new Vessel();
            fake = new FakeRcsVessel { RcsOn = true };
        }

        private double Clock()
        {
            clockReads++;
            double now = ut;
            ut += clockStep;
            return now;
        }

        private RcsService Service()
            => new RcsService(
                new FreeControlEntry(
                    () => ready ? active : throw BridgeException.NotReady("flight scene is not ready"),
                    () => planRunning),
                vessel => fake,
                holder,
                Clock);

        private Dictionary<string, object> Set(string json) => Service().Set(Json.ParseObject(json));

        private string ErrorCode(string json) => Assert.ThrowsExactly<BridgeException>(() => Set(json)).Code;

        private static Dictionary<string, object> TranslationOf(Dictionary<string, object> response)
            => (Dictionary<string, object>)response["translation"];

        private TranslationSession Running()
        {
            TranslationSession session = holder.Current(ut);
            Assert.IsNotNull(session);
            return session;
        }

        private void AssertTranslationUnchanged(TranslationSession before)
        {
            Assert.AreSame(before, holder.Current(ut));
            Assert.AreEqual(before == null ? 0 : 1, TranslationHandlers.Count(active));
            if (before != null)
                Assert.IsTrue(TranslationHandlers.Has(active, before));
        }

        // R01-R7 / R01-A9
        [TestMethod]
        [DataRow(false, "on", true)]
        [DataRow(true, "on", true)]
        [DataRow(false, "off", false)]
        [DataRow(true, "off", false)]
        public void State_SetsTheRcsGroupWhateverItWasBefore(bool before, string state, bool expected)
        {
            fake.RcsOn = before;

            Dictionary<string, object> response = Set("{\"state\":\"" + state + "\"}");

            Assert.AreEqual(expected, fake.RcsOn);
            Assert.AreEqual(expected, response["rcs"]);
            Assert.IsNull(response["translation"]);
        }

        // R01-R8 / R01-A11 (a) and R01-A20
        [TestMethod]
        public void Translation_StartsOnTheActiveVesselAndAnswersIt()
        {
            Dictionary<string, object> response = Set("{\"translation\":{\"x\":0.5,\"z\":1,\"duration_s\":5}}");

            TranslationSession session = Running();
            Assert.IsTrue(TranslationHandlers.Has(active, session));
            Dictionary<string, object> translation = TranslationOf(response);
            Assert.AreEqual(0.5, translation["x"]);
            Assert.AreEqual(0.0, translation["y"]);
            Assert.AreEqual(1.0, translation["z"]);
            Assert.AreEqual(5.0, translation["duration_s"]);
            Assert.AreEqual(105.0, translation["end_ut"]);
            Assert.AreEqual(true, response["rcs"]);
        }

        // R01-R8 / R01-A12: the answer and the callback use the same one clock reading
        [TestMethod]
        public void Translation_EndUtIsTheFirstClockReadingPlusDuration()
        {
            ut = 1234.5;
            clockStep = 0.02;

            Dictionary<string, object> response = Set("{\"translation\":{\"z\":1,\"duration_s\":7.25}}");

            double end = (double)TranslationOf(response)["end_ut"];
            Assert.AreEqual(1234.5 + 7.25, end, 1e-9);
            Assert.AreEqual(1, clockReads);

            clockStep = 0;
            FlightCtrlState before = TranslationHandlers.StateFilledWith(9);
            ut = end - 0.001;
            active.OnFlyByWire(before);
            Assert.AreEqual(-1f, before.Z);

            FlightCtrlState at = TranslationHandlers.StateFilledWith(9);
            ut = end;
            active.OnFlyByWire(at);
            Assert.AreEqual(9f, at.Z);
        }

        // R01-R9 / R01-A13
        [TestMethod]
        public void Translation_WhileRunning_ReplacesTheOldOne()
        {
            Set("{\"translation\":{\"z\":1,\"duration_s\":60}}");
            TranslationSession first = Running();
            ut = 120;

            Dictionary<string, object> response = Set("{\"translation\":{\"x\":1,\"duration_s\":60}}");

            TranslationSession second = Running();
            Assert.AreNotSame(first, second);
            Assert.IsFalse(TranslationHandlers.Has(active, first));
            Assert.IsTrue(TranslationHandlers.Has(active, second));
            Assert.AreEqual(1, TranslationHandlers.Count(active));
            Assert.AreEqual(1.0, TranslationOf(response)["x"]);
            Assert.AreEqual(0.0, TranslationOf(response)["z"]);
            Assert.AreEqual(180.0, TranslationOf(response)["end_ut"]);

            FlightCtrlState state = TranslationHandlers.StateFilledWith(9);
            active.OnFlyByWire(state);
            Assert.AreEqual(-1f, state.X);
            Assert.AreEqual(0f, state.Z);
        }

        // R01-R10 / R01-A14
        [TestMethod]
        public void StopTranslationTrue_StopsTheTranslationAndKeepsRcs()
        {
            Set("{\"translation\":{\"z\":1,\"duration_s\":60}}");

            Dictionary<string, object> response = Set("{\"stop_translation\":true}");

            Assert.IsNull(response["translation"]);
            Assert.AreEqual(true, response["rcs"]);
            Assert.IsNull(holder.Current(ut));
            Assert.AreEqual(0, TranslationHandlers.Count(active));
            Assert.AreEqual(0, fake.Writes.Count);
        }

        // C01-I2: nothing running, nothing to stop
        [TestMethod]
        public void StopTranslationTrue_WhenNothingRuns_DoesNothing()
        {
            Dictionary<string, object> response = Set("{\"stop_translation\":true}");

            Assert.IsNull(response["translation"]);
            Assert.AreEqual(true, response["rcs"]);
            Assert.AreEqual(0, fake.Writes.Count);
        }

        // R01-R11 / R01-A15
        [TestMethod]
        public void StateOff_WhileRunning_TurnsRcsOffAndStopsTheTranslation()
        {
            Set("{\"translation\":{\"z\":1,\"duration_s\":60}}");

            Dictionary<string, object> response = Set("{\"state\":\"off\"}");

            Assert.AreEqual(false, response["rcs"]);
            Assert.IsNull(response["translation"]);
            Assert.IsFalse(fake.RcsOn);
            Assert.IsNull(holder.Current(ut));
            Assert.AreEqual(0, TranslationHandlers.Count(active));
        }

        // R01-R12 / R01-A16
        [TestMethod]
        public void Translation_WithRcsOff_IsBadRequestAndChangesNothing()
        {
            fake.RcsOn = false;

            Assert.AreEqual("bad_request", ErrorCode("{" + Forward5 + "}"));

            Assert.IsFalse(fake.RcsOn);
            Assert.AreEqual(0, fake.Writes.Count);
            AssertTranslationUnchanged(null);
        }

        // R01-R12 / R01-A16: the old translation goes on when the request is refused
        [TestMethod]
        public void Translation_WithRcsOffWhileRunning_KeepsTheOldTranslation()
        {
            Set("{\"translation\":{\"z\":1,\"duration_s\":60}}");
            TranslationSession before = Running();
            fake.RcsOn = false;

            Assert.AreEqual("bad_request", ErrorCode("{\"translation\":{\"x\":1,\"duration_s\":5}}"));

            Assert.IsFalse(fake.RcsOn);
            Assert.AreEqual(0, fake.Writes.Count);
            AssertTranslationUnchanged(before);
        }

        [TestMethod]
        public void Translation_WithStateOnInTheSameCall_TurnsRcsOnAndStarts()
        {
            fake.RcsOn = false;

            Dictionary<string, object> response = Set("{\"state\":\"on\"," + Forward5 + "}");

            Assert.IsTrue(fake.RcsOn);
            Assert.AreEqual(true, response["rcs"]);
            Assert.IsNotNull(TranslationOf(response));
            Assert.AreEqual(1, TranslationHandlers.Count(active));
        }

        // R01-R13 (the game check of R01-A17 is T01_03's)
        [TestMethod]
        [DataRow(false, "")]
        [DataRow(true, "\"state\":\"on\",")]
        [DataRow(false, "\"state\":\"on\",")]
        public void Translation_OnRails_IsBadRequestAndChangesNothing(bool rcsBefore, string stateInput)
        {
            fake.Rails = true;
            fake.RcsOn = rcsBefore;

            Assert.AreEqual("bad_request", ErrorCode("{" + stateInput + Forward5 + "}"));

            Assert.AreEqual(rcsBefore, fake.RcsOn);
            Assert.AreEqual(0, fake.Writes.Count);
            AssertTranslationUnchanged(null);
        }

        [TestMethod]
        public void Translation_OnRailsWhileRunning_KeepsTheOldTranslation()
        {
            Set("{\"translation\":{\"z\":1,\"duration_s\":60}}");
            TranslationSession before = Running();
            fake.Rails = true;

            Assert.AreEqual("bad_request", ErrorCode("{" + Forward5 + "}"));

            AssertTranslationUnchanged(before);
            Assert.AreEqual(0, fake.Writes.Count);
        }

        // R01-R14 / R01-A18
        [TestMethod]
        [DataRow(false, "")]
        [DataRow(true, "")]
        [DataRow(false, "\"state\":\"on\",")]
        [DataRow(true, "\"state\":\"on\",")]
        public void Translation_NotControllable_IsBadRequestAndChangesNothing(bool rcsBefore, string stateInput)
        {
            fake.CanControl = false;
            fake.RcsOn = rcsBefore;

            Assert.AreEqual("bad_request", ErrorCode("{" + stateInput + Forward5 + "}"));

            Assert.AreEqual(rcsBefore, fake.RcsOn);
            Assert.AreEqual(0, fake.Writes.Count);
            AssertTranslationUnchanged(null);
        }

        // R01-A18: the translation that was running goes on
        [TestMethod]
        public void Translation_NotControllableWhileRunning_KeepsTheOldTranslation()
        {
            Set("{\"translation\":{\"z\":1,\"duration_s\":60}}");
            TranslationSession before = Running();
            fake.CanControl = false;

            Assert.AreEqual("bad_request", ErrorCode("{\"state\":\"on\"," + Forward5 + "}"));

            AssertTranslationUnchanged(before);
            Assert.AreEqual(0, fake.Writes.Count);
        }

        // R01-R16 / R01-A20
        [TestMethod]
        public void StateOnOnly_WhileRunning_AnswersTheRunningTranslation()
        {
            Set("{\"translation\":{\"y\":-0.5,\"duration_s\":60}}");
            TranslationSession before = Running();

            Dictionary<string, object> response = Set("{\"state\":\"on\"}");

            Assert.AreEqual(true, response["rcs"]);
            Assert.AreEqual(-0.5, TranslationOf(response)["y"]);
            Assert.AreEqual(160.0, TranslationOf(response)["end_ut"]);
            AssertTranslationUnchanged(before);
        }

        // R01-R16 / R01-A20: a translation whose time has passed is not answered
        [TestMethod]
        public void Call_AfterTheEndOfTheTranslation_AnswersNull()
        {
            Set("{\"translation\":{\"z\":1,\"duration_s\":5}}");
            ut = 105;

            Dictionary<string, object> response = Set("{\"state\":\"on\"}");

            Assert.IsNull(response["translation"]);
            Assert.AreEqual(0, TranslationHandlers.Count(active));
        }

        // stop_translation false is a given input that changes nothing
        [TestMethod]
        public void StopTranslationFalse_WhileRunning_ChangesNothingAndAnswersTheTranslation()
        {
            Set("{\"translation\":{\"z\":1,\"duration_s\":60}}");
            TranslationSession before = Running();

            Dictionary<string, object> response = Set("{\"stop_translation\":false}");

            Assert.AreEqual(true, response["rcs"]);
            Assert.AreEqual(1.0, TranslationOf(response)["z"]);
            Assert.AreEqual(160.0, TranslationOf(response)["end_ut"]);
            Assert.AreEqual(0, fake.Writes.Count);
            AssertTranslationUnchanged(before);
        }

        [TestMethod]
        public void StopTranslationFalse_WhenNothingRuns_AnswersNullTranslation()
        {
            Dictionary<string, object> response = Set("{\"stop_translation\":false}");

            Assert.IsNull(response["translation"]);
            Assert.AreEqual(true, response["rcs"]);
            Assert.AreEqual(0, TranslationHandlers.Count(active));
        }

        [TestMethod]
        public void StopTranslationFalseWithTranslation_WhileRunning_ReplacesTheOldTranslation()
        {
            Set("{\"translation\":{\"z\":1,\"duration_s\":60}}");
            TranslationSession first = Running();
            ut = 120;

            Dictionary<string, object> response = Set("{\"stop_translation\":false,\"translation\":{\"x\":1,\"duration_s\":60}}");

            Assert.IsFalse(TranslationHandlers.Has(active, first));
            Assert.AreEqual(1, TranslationHandlers.Count(active));
            Assert.AreEqual(1.0, TranslationOf(response)["x"]);
            Assert.AreEqual(180.0, TranslationOf(response)["end_ut"]);
        }

        [TestMethod]
        public void StopTranslationNullWithStateOn_WhileRunning_DoesNotStopTheTranslation()
        {
            Set("{\"translation\":{\"z\":1,\"duration_s\":60}}");
            TranslationSession before = Running();

            Dictionary<string, object> response = Set("{\"state\":\"on\",\"stop_translation\":null}");

            Assert.IsNotNull(response["translation"]);
            AssertTranslationUnchanged(before);
        }

        // R01-R23: the entry check comes before the input is read
        [TestMethod]
        public void NotReady_ComesBeforeAnyInputIsRead()
        {
            ready = false;

            Assert.AreEqual("not_ready", ErrorCode("{}"));
            Assert.AreEqual("not_ready", ErrorCode("{\"state\":\"maybe\"}"));
            Assert.AreEqual("not_ready", ErrorCode("{\"state\":\"on\"," + Forward5 + "}"));
            Assert.AreEqual(0, fake.Reads);
            Assert.AreEqual(0, fake.Writes.Count);
            Assert.AreEqual(0, clockReads);
        }

        // R01-R24
        [TestMethod]
        public void PlanRunning_IsBadRequestAndChangesNothing()
        {
            Set("{\"translation\":{\"z\":1,\"duration_s\":60}}");
            TranslationSession before = Running();
            int writes = fake.Writes.Count;
            planRunning = true;

            Assert.AreEqual("bad_request", ErrorCode("{\"state\":\"off\"}"));
            Assert.AreEqual("bad_request", ErrorCode("{" + Forward5 + "}"));
            Assert.AreEqual("bad_request", ErrorCode("{\"stop_translation\":true}"));

            Assert.AreEqual(writes, fake.Writes.Count);
            Assert.IsTrue(fake.RcsOn);
            AssertTranslationUnchanged(before);
        }

        // R01-R24: a bad input is refused the same way, without touching the vessel
        [TestMethod]
        [DataRow("{}")]
        [DataRow("{\"state\":\"maybe\"}")]
        [DataRow("{\"state\":\"off\",\"translation\":{\"z\":1,\"duration_s\":5}}")]
        [DataRow("{\"stop_translation\":true,\"translation\":{\"z\":1,\"duration_s\":5}}")]
        [DataRow("{\"translation\":{\"z\":1}}")]
        public void BadInput_IsBadRequestBeforeTheVesselIsTouched(string json)
        {
            Assert.AreEqual("bad_request", ErrorCode(json));

            Assert.AreEqual(0, fake.Reads);
            Assert.AreEqual(0, fake.Writes.Count);
            Assert.AreEqual(0, TranslationHandlers.Count(active));
        }
    }
}
