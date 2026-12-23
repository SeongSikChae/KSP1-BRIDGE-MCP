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
    public sealed class ClosestCorrectionTests
    {
        private const double NodeUt = 1000;

        public TestContext TestContext { get; set; }

        private static RendezvousStates States(TestConic active, TestConic target, double floorM = TestConic.AtmosphereM)
            => new RendezvousStates(active.StateAt(NodeUt), target.StateAt(NodeUt), TestConic.Mu, TestConic.Radius, floorM);

        private ClosestResult Solve(TestConic active, TestConic target, double distanceM, double floorM = TestConic.AtmosphereM)
        {
            Stopwatch watch = Stopwatch.StartNew();
            ClosestResult result = ClosestCorrection.Solve(States(active, target, floorM), NodeUt, distanceM);
            TestContext.WriteLine(distanceM + " m: " + watch.ElapsedMilliseconds + " ms, " + result.Found.Count + " found, best " +
                                  result.Best?.DeltaV.Length + " m/s");
            return result;
        }

        private static TestConic After(TestConic active, Vec deltaV)
        {
            OrbitState state = active.StateAt(NodeUt);
            return TestConic.Through(new OrbitState(state.Position, state.Velocity + deltaV), NodeUt);
        }

        /// <summary>Checks both conditions with the test orbits.</summary>
        private static void AssertMeets(TestConic active, TestConic target, ClosestSolution solution, double distanceM,
            double floorM = TestConic.AtmosphereM)
        {
            TestConic after = After(active, solution.DeltaV);
            Assert.IsTrue(after.PeriodS.HasValue, "open orbit after the node");
            double closest = after.Closest(target, NodeUt, NodeUt + after.PeriodS.Value, out double when);
            Assert.AreEqual(distanceM, closest, ClosestCorrection.ToleranceM(distanceM),
                "distance with " + solution.DeltaV + " at " + when + " (solution " + solution.DistanceM + " at " + solution.Ut + ")");
            double lowest = after.LowestAltitude(NodeUt, when, enoughM: floorM);
            Assert.IsTrue(lowest >= floorM - 0.01, "altitude " + lowest + " with " + solution.DeltaV);
        }

        private static readonly TestConic Active = TestConic.Circle(100000);

        /// <summary>A circular orbit on which the craft is this far ahead of <see cref="Active"/> at the node time.</summary>
        private static TestConic Ahead(double altitudeM, double angleRad)
        {
            Vec own = Active.StateAt(NodeUt).Position;
            return TestConic.Circle(altitudeM, Math.Atan2(own.Y, own.X) + angleRad, NodeUt);
        }

        private void SolvesAsSpecified(TestConic target, double distanceM)
        {
            ClosestResult result = Solve(Active, target, distanceM);
            Assert.IsNotNull(result.Best);

            double longer = Math.Max(Active.PeriodS.Value, target.PeriodS ?? 0);
            double span = 3 * longer;
            double[] tried = result.TriedUts.OrderBy(t => t).ToArray();
            Assert.AreEqual(NodeUt, tried.First());
            Assert.AreEqual(NodeUt + span, tried.Last(), 1e-6);
            for (int i = 1; i < tried.Length; i++)
                Assert.IsTrue(tried[i] - tried[i - 1] <= span / 2000 + 1e-6);

            Assert.AreEqual(result.Found.Min(s => s.DeltaV.Length), result.Best.DeltaV.Length);
            Parallel.ForEach(result.Found, solution => AssertMeets(Active, target, solution, distanceM));
        }

        [TestMethod]
        public void SolvesForAHigherCircularTarget()
        {
            SolvesAsSpecified(TestConic.Circle(130000, 0.3, NodeUt), 100);
        }

        [TestMethod]
        public void SolvesForAnEccentricTarget()
        {
            SolvesAsSpecified(TestConic.Of(720000, 0.3, 70, NodeUt - 400), 100);
        }

        [TestMethod]
        public void SolvesForATargetInAnotherPlane()
        {
            SolvesAsSpecified(TestConic.Circle(120000, 0.5, NodeUt, inclinationDeg: 5), 100);
        }

        [TestMethod]
        public void SolvesForAHyperbolicTarget()
        {
            SolvesAsSpecified(TestConic.Of(800000, 1.3, 30, NodeUt + 600), 100);
        }

        [TestMethod]
        public void KeepsTheOrbitWhenItAlreadyGivesTheDistance()
        {
            TestConic target = Ahead(110000, 0.2);
            double current = Active.Closest(target, NodeUt, NodeUt + Active.PeriodS.Value, out _);

            SolvesAsSpecified(target, current);

            Assert.AreEqual(0, Solve(Active, target, current).Best.DeltaV.Length);
        }

        [TestMethod]
        public void SolvesForZeroDistance()
        {
            SolvesAsSpecified(TestConic.Circle(130000, 0.3, NodeUt), 0);
        }

        [TestMethod]
        public void SolvesForADistanceAboveTheCurrentClosestApproach()
        {
            TestConic target = Ahead(110000, 0.2);
            double current = Active.Closest(target, NodeUt, NodeUt + Active.PeriodS.Value, out _);
            double now = (target.StateAt(NodeUt).Position - Active.StateAt(NodeUt).Position).Length;
            Assert.IsTrue(current + 5000 < now);

            SolvesAsSpecified(target, current + 5000);
        }

        [TestMethod]
        public void FindsNothingFartherThanTheTwoAreAtTheNode()
        {
            TestConic target = TestConic.Circle(130000, 0.3, NodeUt);
            double now = (target.StateAt(NodeUt).Position - Active.StateAt(NodeUt).Position).Length;

            Assert.IsNull(Solve(Active, target, now * 1.02 + 2).Best);
        }

        [TestMethod]
        public void FindsNothingWhenOnlyALowPathGivesTheDistance()
        {
            TestConic target = TestConic.Circle(50000, 0.3, NodeUt);

            Assert.IsNotNull(Solve(Active, target, 100, floorM: 0).Best);
            Assert.IsNull(Solve(Active, target, 100).Best);
        }

        [TestMethod]
        public void PassesOverTheCheapestSolutionThatGoesLow()
        {
            TestConic target = Ahead(100000, Math.PI / 6);

            ClosestSolution low = Solve(Active, target, 100, floorM: 0).Best;
            TestConic lowOrbit = After(Active, low.DeltaV);
            Assert.IsTrue(lowOrbit.PeriapsisRadiusM < TestConic.Radius + TestConic.AtmosphereM);
            Assert.IsTrue(lowOrbit.LowestAltitude(NodeUt, low.Ut) < TestConic.AtmosphereM);

            ClosestSolution high = Solve(Active, target, 100).Best;
            AssertMeets(Active, target, high, 100);
        }

        [TestMethod]
        public void DoesNotKeepAnOrbitThatDipsBeforeItsClosestApproach()
        {
            double periapsis = TestConic.Radius + 50000;
            double apoapsis = TestConic.Radius + 200000;
            double eccentricity = (apoapsis - periapsis) / (apoapsis + periapsis);
            TestConic shape = TestConic.Of(periapsis, eccentricity);
            // At the apoapsis 120 s before the node; the target is on the same orbit 2 s ahead.
            double atApoapsis = NodeUt - 120;
            double periapsisUt = atApoapsis - shape.PeriodS.Value / 2;
            TestConic active = TestConic.Of(periapsis, eccentricity, periapsisUt: periapsisUt);
            TestConic target = TestConic.Of(periapsis, eccentricity, periapsisUt: periapsisUt - 2);
            double apart = (target.StateAt(atApoapsis).Position - active.StateAt(atApoapsis).Position).Length;
            Assert.AreEqual(apart, active.Closest(target, NodeUt, NodeUt + active.PeriodS.Value, out double when),
                ClosestCorrection.ToleranceM(apart));
            Assert.IsTrue(active.LowestAltitude(NodeUt, when) < TestConic.AtmosphereM);

            ClosestSolution best = Solve(active, target, apart).Best;

            Assert.IsTrue(best.DeltaV.Length > 0);
            AssertMeets(active, target, best, apart);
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
            double transfer = Math.PI * Math.Sqrt(Math.Pow((r1 + r2) / 2, 3) / TestConic.Mu);
            double targetRate = Math.Sqrt(TestConic.Mu / (r2 * r2 * r2));
            TestConic active = TestConic.Circle(fromKm * 1000.0);
            OrbitState own = active.StateAt(NodeUt);
            double angle = Math.Atan2(own.Position.Y, own.Position.X);
            TestConic target = TestConic.Circle(toKm * 1000.0, angle + Math.PI - targetRate * transfer, NodeUt);
            double hohmann = Math.Sqrt(TestConic.Mu / r1) * Math.Abs(Math.Sqrt(2 * r2 / (r1 + r2)) - 1);

            ClosestSolution best = Solve(active, target, 100).Best;

            Assert.IsNotNull(best);
            Assert.IsTrue(best.DeltaV.Length <= 2 * hohmann, best.DeltaV.Length + " m/s, Hohmann " + hohmann);
            AssertMeets(active, target, best, 100);
        }
    }
}
