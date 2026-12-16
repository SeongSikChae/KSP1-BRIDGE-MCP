using Microsoft.VisualStudio.TestTools.UnitTesting;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Debug.Tests
{
    [TestClass]
    public sealed class FlyVesselCheckTests
    {
        private static FlyFacts Target() => new FlyFacts { Found = true, Owned = true, InFlight = true, InSavedState = true, Name = "Kerbal X" };

        private static SaveCandidate Candidate(uint id, bool destroyed = false, bool persistent = false, bool commandable = false)
            => new SaveCandidate { PersistentId = id, Destroyed = destroyed, IsPersistent = persistent, IsCommandable = commandable };

        [TestMethod]
        public void ReadId_AcceptsTheEndsOfTheRange()
        {
            Assert.IsNull(FlyVesselCheck.ReadId(0, out uint low));
            Assert.AreEqual(0u, low);
            Assert.IsNull(FlyVesselCheck.ReadId(4294967295d, out uint high));
            Assert.AreEqual(uint.MaxValue, high);
        }

        [TestMethod]
        public void ReadId_RejectsOutOfRangeFractionAndNaN()
        {
            foreach (double raw in new[] { -1d, 4294967296d, 1.5, double.NaN })
                Assert.IsNotNull(FlyVesselCheck.ReadId(raw, out _), "raw: " + raw);
        }

        [TestMethod]
        public void FindSavedIndex_WithoutBudgetOrDestroyed_IsTheListPosition()
        {
            List<SaveCandidate> list = new List<SaveCandidate> { Candidate(1), Candidate(2), Candidate(3) };
            Assert.AreEqual(0, FlyVesselCheck.FindSavedIndex(list, -1, 1));
            Assert.AreEqual(2, FlyVesselCheck.FindSavedIndex(list, -1, 3));
        }

        [TestMethod]
        public void FindSavedIndex_DestroyedVesselIsSkipped()
        {
            List<SaveCandidate> list = new List<SaveCandidate> { Candidate(1), Candidate(2, destroyed: true), Candidate(3) };
            Assert.AreEqual(1, FlyVesselCheck.FindSavedIndex(list, -1, 3));
            Assert.AreEqual(-1, FlyVesselCheck.FindSavedIndex(list, -1, 2));
        }

        [TestMethod]
        public void FindSavedIndex_BudgetDropsTheFirstUnkeptDebrisOnly()
        {
            List<SaveCandidate> list = new List<SaveCandidate> { Candidate(1), Candidate(2), Candidate(3, commandable: true) };
            Assert.AreEqual(-1, FlyVesselCheck.FindSavedIndex(list, 2, 1));
            Assert.AreEqual(0, FlyVesselCheck.FindSavedIndex(list, 2, 2));
            Assert.AreEqual(1, FlyVesselCheck.FindSavedIndex(list, 2, 3));
        }

        [TestMethod]
        public void FindSavedIndex_PersistentDebrisAndCommandableVesselsSurviveTheBudget()
        {
            List<SaveCandidate> list = new List<SaveCandidate> { Candidate(1, persistent: true), Candidate(2, commandable: true), Candidate(3, commandable: true) };
            Assert.AreEqual(0, FlyVesselCheck.FindSavedIndex(list, 1, 1));
            Assert.AreEqual(1, FlyVesselCheck.FindSavedIndex(list, 1, 2));
            Assert.AreEqual(2, FlyVesselCheck.FindSavedIndex(list, 1, 3));
        }

        [TestMethod]
        public void FindSavedIndex_UnknownIdIsMinusOne()
            => Assert.AreEqual(-1, FlyVesselCheck.FindSavedIndex(new List<SaveCandidate> { Candidate(1) }, -1, 99));

        [TestMethod]
        public void Decide_NotFound_IsRejected()
        {
            Assert.AreEqual(SwitchOutcome.Reject, FlyVesselCheck.Decide(new FlyFacts(), true, "CLEAR").Outcome);
            Assert.AreEqual(SwitchOutcome.Reject, FlyVesselCheck.Decide(null, true, "CLEAR").Outcome);
        }

        [TestMethod]
        public void Decide_FlightNotActiveFailedCheckRejectsWithStatusName()
        {
            foreach (bool inSavedState in new[] { true, false })
            {
                FlyFacts t = Target();
                t.InSavedState = inSavedState;
                SwitchDecision d = FlyVesselCheck.Decide(t, false, "NOT_IN_ATMOSPHERE");
                Assert.AreEqual(SwitchOutcome.Reject, d.Outcome);
                StringAssert.Contains(d.Reason, "NOT_IN_ATMOSPHERE");
            }
        }

        [TestMethod]
        public void Decide_NotOwnedWithFailedCheck_RejectsWithStatusName()
        {
            FlyFacts t = Target();
            t.Owned = false;
            SwitchDecision d = FlyVesselCheck.Decide(t, false, "NOT_UNDER_ACCELERATION");
            Assert.AreEqual(SwitchOutcome.Reject, d.Outcome);
            StringAssert.Contains(d.Reason, "NOT_UNDER_ACCELERATION");
        }

        [TestMethod]
        public void Decide_NotOwned_IsRejectedWhateverForce()
        {
            FlyFacts t = Target();
            t.Owned = false;
            Assert.AreEqual(SwitchOutcome.Reject, FlyVesselCheck.Decide(t, false, "CLEAR").Outcome);
            SwitchDecision forced = FlyVesselCheck.Decide(t, true, "NOT_IN_ATMOSPHERE");
            Assert.AreEqual(SwitchOutcome.Reject, forced.Outcome);
            StringAssert.Contains(forced.Reason, "not owned");
        }

        [TestMethod]
        public void Decide_FlightNotActiveForceProceedsWhateverTheCheck()
        {
            foreach (string result in new[] { "CLEAR", "NOT_IN_ATMOSPHERE", "NOT_UNDER_ACCELERATION", "NOT_WHILE_ABOUT_TO_CRASH" })
                Assert.AreEqual(SwitchOutcome.Proceed, FlyVesselCheck.Decide(Target(), true, result).Outcome, result);
        }

        [TestMethod]
        public void Decide_FlightNotActiveClearCheckProceeds()
            => Assert.AreEqual(SwitchOutcome.Proceed, FlyVesselCheck.Decide(Target(), false, "CLEAR").Outcome);

        [TestMethod]
        public void Decide_SpaceCenterIgnoresTheCheckResult()
        {
            FlyFacts t = Target();
            t.InFlight = false;
            Assert.AreEqual(SwitchOutcome.Proceed, FlyVesselCheck.Decide(t, false, null).Outcome);
        }

        [TestMethod]
        public void Decide_NotInSavedStateRejects()
        {
            foreach (bool force in new[] { false, true })
            {
                foreach (string result in new[] { "CLEAR", "NOT_IN_ATMOSPHERE" })
                {
                    FlyFacts t = Target();
                    t.InSavedState = false;
                    Assert.AreEqual(SwitchOutcome.Reject, FlyVesselCheck.Decide(t, force, result).Outcome, force + " " + result);
                }
            }
        }

        [TestMethod]
        public void Decide_ActiveOwnedIsAlreadyWhateverElse()
        {
            foreach (bool force in new[] { false, true })
            {
                foreach (string result in new[] { "CLEAR", "NOT_IN_ATMOSPHERE" })
                {
                    foreach (bool inSavedState in new[] { true, false })
                    {
                        FlyFacts t = Target();
                        t.Active = true;
                        t.InSavedState = inSavedState;
                        Assert.AreEqual(SwitchOutcome.Already, FlyVesselCheck.Decide(t, force, result).Outcome);
                    }
                }
            }
        }
    }
}
