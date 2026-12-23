using KspBridge.Mod.Modules.Maneuver;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using static KspBridge.Mod.Modules.Maneuver.Tests.TestData;

namespace KspBridge.Mod.Modules.Maneuver.Tests
{
    [TestClass]
    public sealed class SearchWindowTests
    {
        private const double Now = 1000;
        private const double Period = 2000;

        private static ReferenceOrbit Reference(SegmentEnd end = SegmentEnd.Final, double endUt = 0) => new ReferenceOrbit
        {
            Period = Period,
            ObtAt = ut => ut % Period,
            End = end,
            EndUt = endUt,
        };

        private static SearchWindow Window(double startUt, double? targetPeriodS, double? lastNodeUt = null)
            => SearchWindow.For(startUt, Now, lastNodeUt, Reference(), targetPeriodS).Value;

        [TestMethod]
        public void RunsForTheSynodicPeriod()
        {
            // 1 / (1/2000 - 1/2500) = 10000.
            SearchWindow window = Window(Now + 100, 2500);

            Assert.AreEqual(Now + 100, window.FromUt);
            Assert.AreEqual(Now + 10100, window.ToUt, 1e-6);
        }

        [TestMethod]
        [DataRow(2000.0)]
        [DataRow(2010.0)]
        public void RunsForTenPeriodsAtMost(double targetPeriodS)
        {
            Assert.AreEqual(Now + 100 + 10 * Period, Window(Now + 100, targetPeriodS).ToUt, 1e-6);
        }

        [TestMethod]
        public void RunsForOnePeriodWithAnOpenTargetOrbit()
        {
            Assert.AreEqual(Now + 100 + Period, Window(Now + 100, null).ToUt, 1e-6);
        }

        [TestMethod]
        public void BeginsAfterNowAndTheLastNodeAndEndsWhereItDidBefore()
        {
            SearchWindow early = Window(Now - 300, null);
            Assert.IsTrue(early.FromUt > Now && early.FromUt < Now + 0.01);
            Assert.AreEqual(Now - 300 + Period, early.ToUt, 1e-6);

            SearchWindow behindANode = Window(Now + 100, null, lastNodeUt: Now + 500);
            Assert.IsTrue(behindANode.FromUt > Now + 500 && behindANode.FromUt < Now + 500.01);
            Assert.AreEqual(Now + 100 + Period, behindANode.ToUt, 1e-6);
        }

        [TestMethod]
        [DataRow((int)SegmentEnd.Escape)]
        [DataRow((int)SegmentEnd.Encounter)]
        public void EndsBeforeTheReferenceOrbitLeavesItsBody(int end)
        {
            ReferenceOrbit reference = Reference((SegmentEnd)end, Now + 700);

            SearchWindow window = SearchWindow.For(Now + 100, Now, null, reference, null).Value;

            Assert.IsTrue(window.ToUt < Now + 700 && window.ToUt > Now + 699.99);
            Assert.IsNull(SearchWindow.For(Now + 800, Now, null, reference, null));
        }

        [TestMethod]
        public void IsEmptyWhenAllOfItIsPast()
        {
            Assert.IsNull(SearchWindow.For(Now - 3000, Now, null, Reference(), null));
            Assert.IsNull(SearchWindow.For(Now + 100, Now, Now + 9000, Reference(), null));
        }

        [TestMethod]
        public void StartsWhereTheTimeOfTheRequestSays()
        {
            double Start(string key, object value, double? lastNodeUt = null) => NodeTime.SearchStart(
                NodeArgs.Create(Args((key, value), ("goal", Args(("intercept", true))))), Now, lastNodeUt, Reference());

            Assert.AreEqual(Now - 300, Start("ut", Now - 300));
            Assert.AreEqual(Now + 600, Start("in_s", 600.0));
            // The first periapsis after now, and after the last node.
            Assert.AreEqual(Period, Start("at", "periapsis"), 1e-6);
            Assert.AreEqual(3 * Period, Start("at", "periapsis", lastNodeUt: 2 * Period + 100), 1e-6);
        }
    }
}
