using Microsoft.VisualStudio.TestTools.UnitTesting;
using System;
using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Modules.Target.Tests
{
    [TestClass]
    public sealed class ClosestReportTests
    {
        private static readonly TestOrbit Low = new TestOrbit(700000, 0);
        private static readonly TestOrbit High = new TestOrbit(1400000, 0);
        private static readonly TestOrbit Open = new TestOrbit(700000, 1.5);

        private static readonly NodeFacts[] NoNodes = new NodeFacts[0];

        private static CraftFacts Craft(TestOrbit orbit, string body = "Kerbin", string situation = "ORBITING")
            => FakeWorld.Orbiting(body, orbit, situation);

        private static void AssertReason(string reason, ClosestReport report)
        {
            Assert.IsNull(report.Closest);
            Assert.AreEqual(reason, report.Unavailable);
        }

        private static double Value(ClosestReport report, string name)
        {
            Assert.IsNull(report.Unavailable);
            CollectionAssert.AreEquivalent(
                new[] { "ut", "in_s", "distance_m", "relative_speed_mps" }, report.Closest.Keys.ToArray());
            return (double)report.Closest[name];
        }

        [TestMethod]
        public void BodyTarget_HasNoClosest()
            => AssertReason("body_target", ClosestReport.ForBodyTarget());

        /// <summary>
        /// Each row holds what makes its reason hold, and also what makes every later reason hold that can hold with it.
        /// </summary>
        [TestMethod]
        [DataRow("no_orbit", false, "Mun", true, "LANDED")]
        [DataRow("other_body", true, "Mun", true, "LANDED")]
        [DataRow("open_orbit", true, "Kerbin", true, "LANDED")]
        [DataRow("surface", true, "Kerbin", false, "LANDED")]
        [DataRow("surface", true, "Kerbin", false, "SPLASHED")]
        [DataRow("surface", true, "Kerbin", false, "PRELAUNCH")]
        public void FirstReasonOfTheTableIsGiven(string reason, bool hasAfter, string targetBody, bool isOpen, string situation)
        {
            TestOrbit reference = isOpen ? Open : Low;
            NodeFacts[] nodes = { new NodeFacts(100, hasAfter ? reference.Around("Kerbin") : null) };

            AssertReason(reason,
                ClosestReport.ForCraftTarget(0, nodes, Craft(reference, situation: situation), Craft(High, targetBody)));
        }

        [TestMethod]
        [DataRow("ORBITING", "LANDED")]
        [DataRow("LANDED", "ORBITING")]
        public void EitherCraftOnTheSurface_IsReason(string activeSituation, string targetSituation)
            => AssertReason("surface", ClosestReport.ForCraftTarget(0, NoNodes, Craft(Low, situation: activeSituation),
                Craft(High, situation: targetSituation)));

        [TestMethod]
        public void NodeWithoutAnOrbitAfterIt_IsNotReplacedByTheCurrentOrbit()
        {
            NodeFacts[] nodes = { new NodeFacts(50, Low.Around("Kerbin")), new NodeFacts(100, null) };

            AssertReason("no_orbit", ClosestReport.ForCraftTarget(0, nodes, Craft(Low), Craft(High)));
        }

        /// <summary>An orbit on the high circle that is straight above the craft on the low one at <paramref name="ut"/>.</summary>
        private static TestOrbit HighAboveLowAt(double ut)
        {
            double lead = (360 / Low.PeriodS.Value - 360 / High.PeriodS.Value) * ut;
            return new TestOrbit(1400000, 0, argumentDeg: lead);
        }

        /// <summary>
        /// The two are above each other 1.2 reference periods from now, sooner than one period of the target's orbit. One
        /// reference period from now they are nearer than now.
        /// </summary>
        [TestMethod]
        public void WindowIsOnePeriodOfTheReferenceOrbitFromNow()
        {
            double period = Low.PeriodS.Value;

            ClosestReport report = ClosestReport.ForCraftTarget(1000, NoNodes, Craft(Low),
                Craft(HighAboveLowAt(1000 + 1.2 * period)));

            Assert.AreEqual(1000 + period, Value(report, "ut"), 0.5);
            Assert.AreEqual(period, Value(report, "in_s"), 0.5);
        }

        [TestMethod]
        public void WindowStartsAtTheLastNodeWhenItIsLaterThanNow()
        {
            // Above each other at 100 s, before the node at 500 s.
            TestOrbit target = HighAboveLowAt(100);
            NodeFacts[] nodes = { new NodeFacts(500, Low.Around("Kerbin")) };

            ClosestReport report = ClosestReport.ForCraftTarget(0, nodes, Craft(High), Craft(target));

            Assert.AreEqual(500, Value(report, "ut"), 0.5);
            Assert.AreEqual(500, Value(report, "in_s"), 0.5);
        }

        [TestMethod]
        public void NodeInThePast_LeavesTheWindowAtNow()
        {
            TestOrbit target = HighAboveLowAt(100);
            NodeFacts[] nodes = { new NodeFacts(500, Low.Around("Kerbin")) };

            ClosestReport report = ClosestReport.ForCraftTarget(600, nodes, Craft(Low), Craft(target));

            Assert.AreEqual(600, Value(report, "ut"), 0.5);
            Assert.AreEqual(0, Value(report, "in_s"), 0.5);
        }

        [TestMethod]
        public void Closest_IsTheNearestPassOfTheTwoOrbits()
        {
            TestOrbit reference = new TestOrbit(800000, 0.2, 4, 30, 60, 200);
            TestOrbit target = new TestOrbit(900000, 0.1, 9, 80, 10, 700);

            ClosestReport report = ClosestReport.ForCraftTarget(3000, NoNodes, Craft(reference), Craft(target));

            double ut = Value(report, "ut");
            double sampled = ClosestApproachTests.SampledMinimum(reference, target, 3000, 3000 + reference.PeriodS.Value);
            Assert.IsTrue(ut >= 3000 && ut <= 3000 + reference.PeriodS.Value);
            Assert.AreEqual(ut - 3000, Value(report, "in_s"));
            Assert.AreEqual(sampled, Value(report, "distance_m"), Math.Max(1, 0.001 * sampled));
            Assert.AreEqual((target.StateAt(ut).Velocity - reference.StateAt(ut).Velocity).Length,
                Value(report, "relative_speed_mps"));
        }
    }
}
