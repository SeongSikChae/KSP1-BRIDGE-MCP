using KspBridge.Mod.Modules.Flight;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;

namespace KspBridge.Mod.Modules.Target.Tests
{
    [TestClass]
    public sealed class ClosestApproachTests
    {
        private const double Radius = 700000;
        private const int Samples = 200000;

        /// <summary>The smallest distance of dense samples, narrowed around the lowest of their local minima.</summary>
        internal static double SampledMinimum(TestOrbit first, TestOrbit second, double fromUt, double toUt)
        {
            double Distance(double ut) => (second.StateAt(ut).Position - first.StateAt(ut).Position).Length;

            double step = (toUt - fromUt) / Samples;
            double[] distances = new double[Samples + 1];
            for (int i = 0; i <= Samples; i++)
                distances[i] = Distance(i == Samples ? toUt : fromUt + step * i);

            IEnumerable<int> lowestMinima = Enumerable.Range(0, Samples + 1)
                .Where(i => (i == 0 || distances[i] <= distances[i - 1]) && (i == Samples || distances[i] <= distances[i + 1]))
                .OrderBy(i => distances[i])
                .Take(8);

            double best = distances.Min();
            foreach (int i in lowestMinima)
            {
                double low = Math.Max(fromUt, fromUt + step * (i - 1));
                double high = Math.Min(toUt, fromUt + step * (i + 1));
                for (int round = 0; round < 80; round++)
                {
                    double third = (high - low) / 3;
                    if (Distance(low + third) < Distance(high - third))
                        high -= third;
                    else
                        low += third;
                }
                best = Math.Min(best, Distance(low));
            }
            return best;
        }

        private static Approach Find(TestOrbit first, TestOrbit second, double fromUt, double toUt)
            => ClosestApproach.Find(first.Track, second.Track, fromUt, toUt);

        /// <summary>What is wrong with the approach found for this pair over one period of the first; null when nothing is.</summary>
        private static string Fault(TestOrbit first, TestOrbit second, double fromUt)
        {
            double toUt = fromUt + first.PeriodS.Value;
            Approach found = Find(first, second, fromUt, toUt);
            double sampled = SampledMinimum(first, second, fromUt, toUt);

            if (!(found.Ut >= fromUt && found.Ut <= toUt))
                return "the time " + found.Ut + " is outside the window";
            OrbitState a = first.StateAt(found.Ut), b = second.StateAt(found.Ut);
            if (found.DistanceM != (b.Position - a.Position).Length)
                return "the distance is not the one at the time given";
            if (found.RelativeSpeedMps != (b.Velocity - a.Velocity).Length)
                return "the speed is not the one at the time given";
            if (!(found.DistanceM <= sampled + Math.Max(1, 0.001 * sampled)))
                return "found " + found.DistanceM + " m, sampled " + sampled + " m";
            return null;
        }

        private static IEnumerable<object[]> Pairs()
        {
            TestOrbit circle = new TestOrbit(Radius, 0);
            double speed = Math.Sqrt(TestOrbit.Mu / Radius);
            double nearOne = (800000.0 - 1) / (800000.0 + 1);

            yield return new object[] { "two circles", circle, new TestOrbit(750000, 0, argumentDeg: 40) };
            yield return new object[] { "100 m behind", circle, new TestOrbit(Radius, 0, periapsisUt: 100 / speed) };
            yield return new object[] { "the same orbit", circle, new TestOrbit(Radius, 0) };
            yield return new object[] { "crossing planes", circle, new TestOrbit(Radius, 0, 30, 20, 50) };
            yield return new object[] { "eccentricity 0.98", circle, new TestOrbit(Radius, 0.98, 3, 0, 70, 900) };
            yield return new object[] { "eccentricity 0.999", circle, new TestOrbit(Radius, 0.999, 0, 0, 130, 400) };
            yield return new object[] { "eccentric reference", new TestOrbit(Radius, 0.98), circle };
            yield return new object[] { "periapsis of 1 m", circle, new TestOrbit(1, nearOne, 0, 0, 10, 600) };
            yield return new object[] { "hyperbolic target", circle, new TestOrbit(720000, 1.5, 5, 10, 80, 500) };
            yield return new object[] { "suborbital target", circle, new TestOrbit(100000, 0.75, 1, 0, 30, 300) };
        }

        [TestMethod]
        [DynamicData(nameof(Pairs))]
        public void Find_IsWithinTheAllowanceOfDenseSamples(string name, object first, object second)
        {
            string fault = Fault((TestOrbit)first, (TestOrbit)second, 0);

            Assert.IsNull(fault, name + ": " + fault);
        }

        [TestMethod]
        public void Find_IsWithinTheAllowanceForRandomPairs()
        {
            Random random = new Random(48);
            double Next(double low, double high) => low + (high - low) * random.NextDouble();

            List<(TestOrbit First, TestOrbit Second, double FromUt)> pairs = new List<(TestOrbit, TestOrbit, double)>();
            for (int i = 0; i < 200; i++)
            {
                TestOrbit first = new TestOrbit(Next(Radius, 2000000), Next(0, 0.8), Next(0, 10), Next(0, 360), Next(0, 360),
                    Next(0, 5000));
                double eccentricity = i % 10 == 0 ? Next(1.05, 3) : Next(0, 0.8);
                TestOrbit second = new TestOrbit(Next(Radius, 2000000), eccentricity, Next(0, i % 7 == 0 ? 180 : 10),
                    Next(0, 360), Next(0, 360), Next(0, 5000));
                pairs.Add((first, second, Next(0, 100000)));
            }

            string[] faults = new string[pairs.Count];
            Parallel.For(0, pairs.Count, i => faults[i] = Fault(pairs[i].First, pairs[i].Second, pairs[i].FromUt));

            string[] found = faults.Select((fault, i) => fault == null ? null : "pair " + i + ": " + fault)
                .Where(fault => fault != null).ToArray();
            Assert.IsEmpty(found, string.Join("\n", found));
        }

        [TestMethod]
        [Timeout(30000, CooperativeCancellation = false)]
        public void Find_EndsOnAReferenceOrbitNextToParabolic()
        {
            TestOrbit reference = new TestOrbit(Radius, 1 - 1e-10);
            TestOrbit target = new TestOrbit(750000, 0, argumentDeg: 40);

            Approach found = Find(reference, target, 0, reference.PeriodS.Value);

            Assert.IsTrue(found.Ut >= 0 && found.Ut <= reference.PeriodS.Value);
            // The first 5000 s are part of the window, so the window holds nothing farther than what they hold.
            double sampled = SampledMinimum(reference, target, 0, 5000);
            Assert.IsTrue(found.DistanceM <= sampled + Math.Max(1, 0.001 * sampled), "distance " + found.DistanceM);
        }
    }
}
