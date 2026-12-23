using KspBridge.Mod.Modules.Flight;
using KspBridge.Mod.Modules.Maneuver;
using KspBridge.Mod.Modules.Target;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System;
using System.Diagnostics;
using System.Linq;
using System.Threading.Tasks;

namespace KspBridge.Mod.Modules.Maneuver.Tests
{
    [TestClass]
    public sealed class InterceptSearchTests
    {
        private const double Now = 1000;
        private const double ThresholdM = 10000;

        private static readonly TestConic Low = TestConic.Circle(100000);

        public TestContext TestContext { get; set; }

        private static RendezvousStates States(TestConic active, TestConic target, double floorM = TestConic.AtmosphereM)
            => new RendezvousStates(active.StateAt(Now), target.StateAt(Now), TestConic.Mu, TestConic.Radius, floorM);

        /// <summary>A circular orbit on which the craft is this far ahead of the active one at <paramref name="ut"/>.</summary>
        private static TestConic Ahead(TestConic active, double altitudeM, double angleDeg, double ut = Now,
            double inclinationDeg = 0)
        {
            Vec own = active.StateAt(ut).Position;
            return TestConic.Circle(altitudeM, Math.Atan2(own.Y, own.X) + angleDeg * Math.PI / 180, ut, inclinationDeg);
        }

        /// <summary>The window of a search that starts 600 s from now, without a node or a segment end.</summary>
        private static SearchWindow Window(TestConic active, TestConic target, double startUt = Now + 600,
            double? lastNodeUt = null, SegmentEnd end = SegmentEnd.Final, double endUt = 0)
        {
            ReferenceOrbit reference = new ReferenceOrbit { Period = active.PeriodS.Value, End = end, EndUt = endUt };
            return SearchWindow.For(startUt, Now, lastNodeUt, reference, target.PeriodS).Value;
        }

        private InterceptResult Solve(TestConic active, TestConic target, SearchWindow window,
            double floorM = TestConic.AtmosphereM)
        {
            Stopwatch watch = Stopwatch.StartNew();
            InterceptResult result = InterceptSearch.Solve(States(active, target, floorM), Now, window);
            TestContext.WriteLine(watch.ElapsedMilliseconds + " ms, " + result.TriedUts.Count + " tried, " + result.Found.Count +
                                  " found, best " + result.Best?.ProgradeMps + " m/s at " + result.Best?.Ut);
            return result;
        }

        private static TestConic After(TestConic active, InterceptSolution solution)
        {
            OrbitState state = active.StateAt(solution.Ut);
            Vec velocity = state.Velocity * (1 + solution.ProgradeMps / state.Velocity.Length);
            return TestConic.Through(new OrbitState(state.Position, velocity), solution.Ut);
        }

        /// <summary>Checks both conditions with the test orbits.</summary>
        private static void AssertMeets(TestConic active, TestConic target, InterceptSolution solution,
            double floorM = TestConic.AtmosphereM)
        {
            TestConic after = After(active, solution);
            Assert.IsTrue(after.PeriodS.HasValue, "open orbit after the node");
            double closest = after.Closest(target, solution.Ut, solution.Ut + after.PeriodS.Value, out double when);
            Assert.IsTrue(closest <= ThresholdM + 0.5, closest + " m with " + solution.ProgradeMps + " m/s at " + solution.Ut);
            double lowest = after.LowestAltitude(solution.Ut, when, enoughM: floorM);
            Assert.IsTrue(lowest >= floorM - 0.01, "altitude " + lowest + " with " + solution.ProgradeMps + " m/s at " + solution.Ut);
        }

        private InterceptResult SolvesAsSpecified(TestConic active, TestConic target, SearchWindow window)
        {
            InterceptResult result = Solve(active, target, window);
            Assert.IsNotNull(result.Best);

            double[] tried = result.TriedUts.Distinct().OrderBy(t => t).ToArray();
            Assert.AreEqual(window.FromUt, tried.First());
            Assert.AreEqual(window.ToUt, tried.Last());
            Assert.IsTrue(tried.Length > 360);
            for (int i = 1; i < tried.Length; i++)
                Assert.IsTrue(tried[i] - tried[i - 1] <= active.PeriodS.Value / 144 + 1e-6);

            Assert.AreEqual(result.Found.Min(s => Math.Abs(s.ProgradeMps)), Math.Abs(result.Best.ProgradeMps));
            Assert.IsTrue(result.Found.All(s => s.Ut >= window.FromUt && s.Ut <= window.ToUt));
            Parallel.ForEach(result.Found, solution => AssertMeets(active, target, solution));
            return result;
        }

        [TestMethod]
        public void SolvesForAHigherTargetAhead()
        {
            TestConic target = Ahead(Low, 200000, 60);
            SolvesAsSpecified(Low, target, Window(Low, target));
        }

        [TestMethod]
        public void SolvesForALowerTarget()
        {
            TestConic high = TestConic.Circle(200000);
            TestConic target = Ahead(high, 100000, 60);
            SolvesAsSpecified(high, target, Window(high, target));
        }

        [TestMethod]
        public void SolvesFromAnEccentricOrbit()
        {
            TestConic active = TestConic.Of(690000, 0.08, 40, Now - 300);
            TestConic target = Ahead(active, 250000, 120);
            SolvesAsSpecified(active, target, Window(active, target));
        }

        [TestMethod]
        public void SolvesForAnEccentricTarget()
        {
            TestConic target = TestConic.Of(720000, 0.2, 70, Now - 400);
            SolvesAsSpecified(Low, target, Window(Low, target));
        }

        [TestMethod]
        public void SolvesForATargetInASlightlyDifferentPlane()
        {
            TestConic target = Ahead(Low, 150000, 90, inclinationDeg: 0.9);
            SolvesAsSpecified(Low, target, Window(Low, target));
        }

        [TestMethod]
        public void SolvesForAHyperbolicTarget()
        {
            TestConic target = TestConic.Of(800000, 1.3, 30, Now + 2500);
            SolvesAsSpecified(Low, target, Window(Low, target));
        }

        [TestMethod]
        public void KeepsTheOrbitThatAlreadyPassesWithinTheThreshold()
        {
            // The active vessel catches up with it about 4° a turn.
            TestConic target = Ahead(Low, 105000, 3);

            InterceptResult result = SolvesAsSpecified(Low, target, Window(Low, target));

            Assert.AreEqual(0, result.Best.ProgradeMps);
        }

        [TestMethod]
        public void SearchesOnlyTheWindowTheLastNodeAndTheSegmentEndLeave()
        {
            TestConic target = Ahead(Low, 200000, 60);
            SearchWindow window = Window(Low, target, startUt: Now - 500, lastNodeUt: Now + 900, end: SegmentEnd.Escape,
                endUt: Now + 9000);
            Assert.IsTrue(window.FromUt > Now + 900);
            Assert.IsTrue(window.ToUt < Now + 9000);

            SolvesAsSpecified(Low, target, window);
        }

        [TestMethod]
        public void FindsNothingWhenOnlyAPathThroughTheAtmosphereReachesTheTarget()
        {
            TestConic target = Ahead(Low, 50000, 30);
            SearchWindow window = Window(Low, target);

            Assert.IsNotNull(Solve(Low, target, window, floorM: 0).Best);
            Assert.IsNull(Solve(Low, target, window).Best);
        }

        [TestMethod]
        public void FindsNothingForATargetThatLeavesFasterThanAnyClosedOrbit()
        {
            // Long past its periapsis, far out.
            TestConic target = TestConic.Of(5000000, 3, 0, Now - 20000);

            Assert.IsNull(Solve(Low, target, Window(Low, target)).Best);
        }

        [TestMethod]
        public void PassesOverTheCheapestTransferThatGoesLow()
        {
            TestConic target = Ahead(Low, 100000, 30);
            SearchWindow window = Window(Low, target);

            InterceptSolution low = Solve(Low, target, window, floorM: 0).Best;
            Assert.IsTrue(After(Low, low).PeriapsisRadiusM < TestConic.Radius + TestConic.AtmosphereM);
            double closest = After(Low, low).Closest(target, low.Ut, low.Ut + After(Low, low).PeriodS.Value, out double when);
            Assert.IsTrue(closest <= ThresholdM);
            Assert.IsTrue(After(Low, low).LowestAltitude(low.Ut, when) < TestConic.AtmosphereM);

            InterceptSolution high = Solve(Low, target, window).Best;
            AssertMeets(Low, target, high);
        }

        [TestMethod]
        public void DoesNotKeepAnOrbitThatDipsBeforeItsClosestApproach()
        {
            double periapsis = TestConic.Radius + 50000;
            double apoapsis = TestConic.Radius + 200000;
            double eccentricity = (apoapsis - periapsis) / (apoapsis + periapsis);
            double period = TestConic.Of(periapsis, eccentricity).PeriodS.Value;
            // At the apoapsis 120 s before the search starts; the target is on the same orbit 2 s ahead.
            double startUt = Now + 600;
            double periapsisUt = startUt - 120 - period / 2;
            TestConic active = TestConic.Of(periapsis, eccentricity, periapsisUt: periapsisUt);
            TestConic target = TestConic.Of(periapsis, eccentricity, periapsisUt: periapsisUt - 2);
            double closest = active.Closest(target, startUt, startUt + period, out double when);
            Assert.IsTrue(closest <= ThresholdM);
            Assert.IsTrue(active.LowestAltitude(startUt, when) < TestConic.AtmosphereM);

            InterceptSolution best = Solve(active, target, Window(active, target, startUt)).Best;

            AssertMeets(active, target, best);
            Assert.IsFalse(best.Ut == startUt && best.ProgradeMps == 0);
        }

        [TestMethod]
        [DataRow(100, 200)]
        [DataRow(200, 100)]
        [DataRow(75, 400)]
        [DataRow(400, 75)]
        [DataRow(100, 160)]
        public void StaysWithinTwiceTheHohmannDeltaV(int fromKm, int toKm)
        {
            double r1 = TestConic.Radius + fromKm * 1000.0;
            double r2 = TestConic.Radius + toKm * 1000.0;
            double hohmann = Math.Sqrt(TestConic.Mu / r1) * Math.Abs(Math.Sqrt(2 * r2 / (r1 + r2)) - 1);
            TestConic active = TestConic.Circle(fromKm * 1000.0);
            foreach (int angle in new[] { 0, 90, 180, 270 })
            {
                TestConic target = Ahead(active, toKm * 1000.0, angle);

                InterceptSolution best = Solve(active, target, Window(active, target)).Best;

                Assert.IsNotNull(best, angle + "°");
                Assert.IsTrue(Math.Abs(best.ProgradeMps) <= 2 * hohmann,
                    angle + "°: " + best.ProgradeMps + " m/s, Hohmann " + hohmann);
                AssertMeets(active, target, best);
            }
        }
    }
}
