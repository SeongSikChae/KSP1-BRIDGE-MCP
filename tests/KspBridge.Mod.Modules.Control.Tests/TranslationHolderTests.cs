using KspBridge.Mod.Core;
using KspBridge.Mod.Core.Tests;
using Microsoft.VisualStudio.TestTools.UnitTesting;

namespace KspBridge.Mod.Modules.Control.Tests
{
    [TestClass]
    public sealed class TranslationHolderTests
    {
        private double ut;
        private TranslationHolder holder;
        private TranslationStatus status;
        private Coordinator coordinator;
        private Vessel active;
        private Vessel other;

        [TestInitialize]
        public void Init()
        {
            ut = 100;
            holder = new TranslationHolder(() => ut);
            status = new TranslationStatus();
            status.Provide(holder.IsActive);
            coordinator = new Coordinator(new StepRegistry(), new EventLog(() => ut), () => ut, new FakePlanWorld(), () => null, () => 1, null, status);
            active = new Vessel();
            other = new Vessel();
        }

        private TranslationSession Start(Vessel vessel, double durationS = 10)
            => holder.Start(vessel, new TranslationInput(0, 0, 1, durationS), ut + durationS);

        private void AssertNothingRunning()
        {
            Assert.IsFalse(status.IsActive(ut));
            Assert.AreEqual(0, TranslationHandlers.Count(active));
            Assert.AreEqual(0, TranslationHandlers.Count(other));
        }

        // R01-A11 (a)
        [TestMethod]
        public void Start_HangsTheCallbackOnThatVesselOnly()
        {
            TranslationSession session = Start(active);

            Assert.IsTrue(TranslationHandlers.Has(active, session));
            Assert.AreEqual(0, TranslationHandlers.Count(other));
            Assert.IsTrue(status.IsActive(ut));
        }

        // R01-A11 (b)
        [TestMethod]
        public void CallbackAtTheEnd_ClearsTheTranslation()
        {
            Start(active);
            ut = 110;

            active.OnFlyByWire(TranslationHandlers.StateFilledWith(0));

            AssertNothingRunning();
        }

        // R01-A11 (c): a vessel on rails never calls the callback
        [TestMethod]
        public void CoordinatorFixedUpdateAtTheEnd_ClearsTheTranslationWithoutTheCallback()
        {
            Start(active);
            ut = 110;

            coordinator.FixedUpdate();

            AssertNothingRunning();
        }

        // R01-A11 (d)
        [TestMethod]
        public void CallbackThenFixedUpdateAtTheEnd_ClearsItOnce()
        {
            Start(active);
            ut = 110;

            active.OnFlyByWire(TranslationHandlers.StateFilledWith(0));
            coordinator.FixedUpdate();

            AssertNothingRunning();
        }

        // R01-A11 (d)
        [TestMethod]
        public void FixedUpdateThenCallbackAtTheEnd_ClearsItOnce()
        {
            Start(active);
            ut = 110;
            FlightCtrlState state = TranslationHandlers.StateFilledWith(9);

            coordinator.FixedUpdate();
            active.OnFlyByWire(state);

            AssertNothingRunning();
            Assert.AreEqual(9f, state.Z);
        }

        [TestMethod]
        public void FixedUpdateBeforeTheEnd_KeepsTheTranslation()
        {
            TranslationSession session = Start(active);
            ut = 109.98;

            coordinator.FixedUpdate();

            Assert.IsTrue(status.IsActive(ut));
            Assert.IsTrue(TranslationHandlers.Has(active, session));
        }

        // R01-A13
        [TestMethod]
        public void StartWhileRunning_TakesTheOldCallbackOffAndHangsTheNewOne()
        {
            TranslationSession first = Start(active);
            ut = 120;

            TranslationSession second = Start(active, 60);

            Assert.IsFalse(TranslationHandlers.Has(active, first));
            Assert.IsTrue(TranslationHandlers.Has(active, second));
            Assert.AreEqual(1, TranslationHandlers.Count(active));
            Assert.AreSame(second, holder.Current(ut));
        }

        [TestMethod]
        public void Stop_TakesTheCallbackOffAndIsRepeatable()
        {
            Start(active);

            holder.Stop();
            holder.Stop();

            AssertNothingRunning();
        }

        [TestMethod]
        public void Current_AtOrAfterTheEnd_StopsAndGivesNull()
        {
            TranslationSession session = Start(active);

            Assert.IsNull(holder.Current(110));

            Assert.IsTrue(session.Released);
            Assert.AreEqual(0, TranslationHandlers.Count(active));
        }

        // R01-A19: each game change, started afresh each time
        [TestMethod]
        [DataRow(0)]
        [DataRow(1)]
        [DataRow(2)]
        public void GameChange_StopsTheTranslationBeforeTheNextFrame(int change)
        {
            Subscriptions subscriptions = new Subscriptions(null);
            holder.StopOnGameChanges(subscriptions);
            Start(active);

            switch (change)
            {
                case 0:
                    GameEvents.onGameSceneLoadRequested.Fire(GameScenes.SPACECENTER);
                    break;
                case 1:
                    GameEvents.onVesselChange.Fire(other);
                    break;
                default:
                    subscriptions.ReleaseAll();
                    break;
            }

            AssertNothingRunning();
            FlightCtrlState state = TranslationHandlers.StateFilledWith(9);
            active.OnFlyByWire(state);
            Assert.AreEqual(9f, state.X);
            Assert.AreEqual(9f, state.Y);
            Assert.AreEqual(9f, state.Z);
            subscriptions.ReleaseAll();
        }

        [TestMethod]
        public void GameChangeAfterTheSubscriptionsAreReleased_LeavesTheTranslationAlone()
        {
            Subscriptions subscriptions = new Subscriptions(null);
            holder.StopOnGameChanges(subscriptions);
            subscriptions.ReleaseAll();
            TranslationSession session = Start(active);

            GameEvents.onGameSceneLoadRequested.Fire(GameScenes.SPACECENTER);
            GameEvents.onVesselChange.Fire(other);

            Assert.IsTrue(TranslationHandlers.Has(active, session));
        }
    }
}
