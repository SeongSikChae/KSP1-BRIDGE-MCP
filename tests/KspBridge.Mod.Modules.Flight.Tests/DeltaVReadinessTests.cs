using Microsoft.VisualStudio.TestTools.UnitTesting;

namespace KspBridge.Mod.Modules.Flight.Tests
{
    [TestClass]
    public sealed class DeltaVReadinessTests
    {
        private const string NotActive =
            "the game computes delta-v only for the active vessel, and this vessel is not the active one";

        [TestMethod]
        public void InactiveVessel_IsNeverReady()
        {
            Assert.AreEqual(NotActive, DeltaVReadiness.Why(isActiveVessel: false, hasCalculator: true, isReady: true));
            Assert.AreEqual(NotActive, DeltaVReadiness.Why(isActiveVessel: false, hasCalculator: true, isReady: false));
            Assert.AreEqual(NotActive, DeltaVReadiness.Why(isActiveVessel: false, hasCalculator: false, isReady: false));
        }

        [TestMethod]
        public void ActiveVessel_WithAReadyCalculator_HasNoReason()
            => Assert.IsNull(DeltaVReadiness.Why(isActiveVessel: true, hasCalculator: true, isReady: true));

        [TestMethod]
        public void ActiveVessel_WithoutValues_SaysWhatTheCalculatorLacks()
        {
            Assert.AreEqual("the game's delta-v calculator is not attached to the vessel yet",
                DeltaVReadiness.Why(isActiveVessel: true, hasCalculator: false, isReady: false));
            Assert.AreEqual("the game's delta-v calculator has not finished its first calculation yet",
                DeltaVReadiness.Why(isActiveVessel: true, hasCalculator: true, isReady: false));
        }
    }
}
