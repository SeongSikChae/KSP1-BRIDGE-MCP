using Microsoft.VisualStudio.TestTools.UnitTesting;

namespace KspBridge.Mod.Modules.Control.Tests
{
    [TestClass]
    public sealed class TranslationSessionTests
    {
        private double ut;

        private TranslationSession Attached(Vessel vessel)
        {
            TranslationSession session = new TranslationSession(vessel, new TranslationInput(0.25, -0.5, 0.75, 10), 110, () => ut);
            session.Attach();
            return session;
        }

        // R01-A10
        [TestMethod]
        [DataRow(105.0)]
        [DataRow(109.99)]
        public void Callback_BeforeTheEnd_PutsTheTranslationOnTheAxesWithTheGameSigns(double clock)
        {
            Vessel vessel = new Vessel();
            Attached(vessel);
            FlightCtrlState state = TranslationHandlers.StateFilledWith(9);
            ut = clock;

            vessel.OnFlyByWire(state);

            Assert.AreEqual(-0.25f, state.X);
            Assert.AreEqual(-0.5f, state.Y);
            Assert.AreEqual(-0.75f, state.Z);
        }

        // R01-A10
        [TestMethod]
        [DataRow(110.0)]
        [DataRow(130.0)]
        public void Callback_AtOrAfterTheEnd_LeavesTheStateAloneAndTakesItselfOff(double clock)
        {
            Vessel vessel = new Vessel();
            TranslationSession session = Attached(vessel);
            FlightCtrlState state = TranslationHandlers.StateFilledWith(9);
            ut = clock;

            vessel.OnFlyByWire(state);

            Assert.AreEqual(9f, state.X);
            Assert.AreEqual(9f, state.Y);
            Assert.AreEqual(9f, state.Z);
            Assert.IsTrue(session.Released);
            Assert.AreEqual(0, TranslationHandlers.Count(vessel));
        }

        [TestMethod]
        public void Callback_EveryFrameBeforeTheEnd_StaysOnTheVessel()
        {
            Vessel vessel = new Vessel();
            TranslationSession session = Attached(vessel);

            foreach (double clock in new[] { 100.0, 100.02, 105.0, 109.98 })
            {
                ut = clock;
                vessel.OnFlyByWire(TranslationHandlers.StateFilledWith(0));
                Assert.IsTrue(TranslationHandlers.Has(vessel, session));
            }
        }

        [TestMethod]
        public void Release_TakesTheCallbackOffAndIsRepeatable()
        {
            Vessel vessel = new Vessel();
            TranslationSession session = Attached(vessel);

            session.Release();
            session.Release();

            Assert.IsTrue(session.Released);
            Assert.AreEqual(0, TranslationHandlers.Count(vessel));
        }

        [TestMethod]
        public void Describe_HasTheAxesTheDurationAndTheEnd()
        {
            System.Collections.Generic.Dictionary<string, object> description = Attached(new Vessel()).Describe();

            Assert.AreEqual(0.25, description["x"]);
            Assert.AreEqual(-0.5, description["y"]);
            Assert.AreEqual(0.75, description["z"]);
            Assert.AreEqual(10.0, description["duration_s"]);
            Assert.AreEqual(110.0, description["end_ut"]);
        }
    }
}
