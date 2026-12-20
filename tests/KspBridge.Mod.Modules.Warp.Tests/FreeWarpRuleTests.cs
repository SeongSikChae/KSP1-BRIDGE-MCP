using Microsoft.VisualStudio.TestTools.UnitTesting;

namespace KspBridge.Mod.Modules.Warp.Tests
{
    [TestClass]
    public sealed class FreeWarpRuleTests
    {
        private static readonly float[] Rails = { 1, 5, 10, 50, 100, 1000, 10000, 100000 };
        private static readonly float[] Physics = { 1, 2, 3, 4 };

        private static WarpReading Reading(bool rails, int index, double rate, bool settled = true) => new WarpReading
        {
            Rails = rails, Index = index, Rate = rate, Settled = settled,
        };

        [TestMethod]
        public void TopIndex_IsTheHighestRateNotAboveTheRequest()
        {
            Assert.AreEqual(3, FreeWarpRule.TopIndex(60, Rails));
            Assert.AreEqual(4, FreeWarpRule.TopIndex(100, Rails));
            Assert.AreEqual(1, FreeWarpRule.TopIndex(5, Rails));
            Assert.AreEqual(7, FreeWarpRule.TopIndex(1e9, Rails));
            Assert.AreEqual(2, FreeWarpRule.TopIndex(3.5, Physics));
            Assert.AreEqual(3, FreeWarpRule.TopIndex(100, Physics));
        }

        [TestMethod]
        public void TopIndex_BelowTheFirstStepAboveOne_IsZero()
        {
            Assert.AreEqual(0, FreeWarpRule.TopIndex(1, Rails));
            Assert.AreEqual(0, FreeWarpRule.TopIndex(1.5, Rails));
            Assert.AreEqual(0, FreeWarpRule.TopIndex(1.9, Physics));
        }

        [TestMethod]
        public void LowersFirst_OnlyWhenWarpingInTheOtherMode()
        {
            Assert.IsTrue(FreeWarpRule.LowersFirst(false, Reading(true, 3, 50)));
            Assert.IsTrue(FreeWarpRule.LowersFirst(true, Reading(false, 0, 2.5)));
            Assert.IsTrue(FreeWarpRule.LowersFirst(true, Reading(false, 2, 3)));
            Assert.IsFalse(FreeWarpRule.LowersFirst(true, Reading(true, 3, 50)));
            Assert.IsFalse(FreeWarpRule.LowersFirst(false, Reading(true, 0, 1)));
            Assert.IsFalse(FreeWarpRule.LowersFirst(true, Reading(false, 0, 1)));
        }

        [TestMethod]
        public void AfterLowering_IsRateOneInTheSameMode()
        {
            WarpReading after = FreeWarpRule.AfterLowering(Reading(true, 3, 50, settled: false));

            Assert.IsTrue(after.Rails);
            Assert.AreEqual(0, after.Index);
            Assert.AreEqual(1.0, after.Rate);
            Assert.IsFalse(after.Warping);
        }

        [TestMethod]
        public void Limits_PhysicsIsTheTopStepOrNone_ChosenIsTheLower()
        {
            Assert.AreEqual(3, FreeWarpRule.PhysicsLimit(true, Physics));
            Assert.AreEqual(0, FreeWarpRule.PhysicsLimit(false, Physics));
            Assert.AreEqual(2, FreeWarpRule.Chosen(5, 2));
            Assert.AreEqual(3, FreeWarpRule.Chosen(3, 7));
            Assert.AreEqual(0, FreeWarpRule.Chosen(3, 0));
        }

        [TestMethod]
        public void Decide_RailsFromIndexZero_RaisesAtLateUpdate()
        {
            WarpCommand command = FreeWarpRule.Decide(Reading(true, 0, 1), true, 4, Rails);

            Assert.IsTrue(command.Change);
            Assert.IsTrue(command.AtLateUpdate);
            Assert.AreEqual(4, command.Index);
            Assert.IsFalse(command.SwitchMode);
        }

        [TestMethod]
        public void Decide_RaiseWhileTheGameChangesTheRate_IsNotWaitedFor()
        {
            WarpReading changing = Reading(true, 2, 7, settled: false);

            WarpCommand free = FreeWarpRule.Decide(changing, true, 4, Rails);
            WarpCommand step = WarpRule.Decide(changing, true, 4, Rails);

            Assert.IsTrue(free.Change);
            Assert.AreEqual(4, free.Index);
            Assert.IsFalse(free.Instant);
            Assert.IsFalse(step.Change);
        }

        [TestMethod]
        public void Decide_LowerAtOnce_AndOtherModeSwitchesMode()
        {
            WarpCommand lower = FreeWarpRule.Decide(Reading(true, 5, 1000), true, 2, Rails);
            WarpCommand physics = FreeWarpRule.Decide(Reading(true, 0, 1), false, 2, Physics);

            Assert.IsTrue(lower.Change);
            Assert.IsTrue(lower.Instant);
            Assert.AreEqual(2, lower.Index);
            Assert.IsTrue(physics.SwitchMode);
            Assert.IsFalse(physics.Rails);
            Assert.IsFalse(physics.AtLateUpdate);
            Assert.AreEqual(2, physics.Index);
        }

        [TestMethod]
        public void Decide_IndexZero_ReleasesOnlyWhenWarping()
        {
            Assert.IsTrue(FreeWarpRule.Decide(Reading(true, 4, 100), true, 0, Rails).Instant);
            Assert.IsFalse(FreeWarpRule.Decide(Reading(true, 0, 1), true, 0, Rails).Change);
        }

        [TestMethod]
        public void ModeName_IsNoneAtRateOneOtherwiseTheMode()
        {
            Assert.AreEqual("none", FreeWarpRule.ModeName(true, 0));
            Assert.AreEqual("none", FreeWarpRule.ModeName(false, 0));
            Assert.AreEqual("rails", FreeWarpRule.ModeName(true, 2));
            Assert.AreEqual("physics", FreeWarpRule.ModeName(false, 2));
        }
    }
}
