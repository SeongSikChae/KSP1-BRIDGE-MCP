using KspBridge.Mod.Modules.Flight;
using KspBridge.Mod.Modules.Maneuver;
using KspBridge.Mod.Modules.Target;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System;

namespace KspBridge.Mod.Modules.Maneuver.Tests
{
    [TestClass]
    public sealed class KeplerOrbitTests
    {
        private const double Start = 5000;

        private static readonly TestConic[] Conics =
        {
            TestConic.Circle(100000, 1.0, Start),
            TestConic.Of(700000, 0.9, 40, Start - 700, 30),
            TestConic.Of(700000, 1.8, -20, Start + 300, 10),
        };

        private static KeplerOrbit Orbit(TestConic conic)
        {
            OrbitState state = conic.StateAt(Start);
            return new KeplerOrbit(state.Position, state.Velocity, Start, TestConic.Mu);
        }

        private static double Energy(OrbitState s) => Vec.Dot(s.Velocity, s.Velocity) / 2 - TestConic.Mu / s.Position.Length;

        private static void AreClose(double expected, double actual, double relative)
            => Assert.AreEqual(expected, actual, Math.Abs(expected) * relative);

        [TestMethod]
        public void KeepsEnergyAndAngularMomentumAndComesBack()
        {
            foreach (TestConic conic in Conics)
            {
                KeplerOrbit orbit = Orbit(conic);
                OrbitState start = orbit.StateAt(Start);
                foreach (double dt in new[] { -20000.0, -300, 1, 900, 4000, 30000 })
                {
                    OrbitState there = orbit.StateAt(Start + dt);
                    AreClose(Energy(start), Energy(there), 1e-9);
                    Vec h = NodeFrame.Cross(start.Position, start.Velocity);
                    Vec moved = NodeFrame.Cross(there.Position, there.Velocity);
                    Assert.IsTrue((moved - h).Length <= 1e-9 * h.Length, "angular momentum after " + dt);

                    OrbitState back = new KeplerOrbit(there.Position, there.Velocity, Start + dt, TestConic.Mu).StateAt(Start);
                    Assert.IsTrue((back.Position - start.Position).Length <= 1e-3, "position back after " + dt);
                    Assert.IsTrue((back.Velocity - start.Velocity).Length <= 1e-6, "velocity back after " + dt);
                }
            }
        }

        [TestMethod]
        public void AgreesWithTheElements()
        {
            foreach (TestConic conic in Conics)
            {
                KeplerOrbit orbit = Orbit(conic);
                foreach (double dt in new[] { -500.0, 250, 1500, 9000 })
                    Assert.IsTrue((orbit.StateAt(Start + dt).Position - conic.StateAt(Start + dt).Position).Length <= 1e-3);
                AreClose(conic.PeriapsisRadiusM, orbit.PeriapsisRadiusM, 1e-9);
                Assert.AreEqual(conic.PeriodS.HasValue, orbit.PeriodS.HasValue);
                if (orbit.PeriodS is double period)
                {
                    AreClose(conic.PeriodS.Value, period, 1e-9);
                    AreClose(conic.ApoapsisRadiusM, orbit.ApoapsisRadiusM, 1e-9);
                }
                else
                {
                    Assert.IsTrue(double.IsPositiveInfinity(orbit.ApoapsisRadiusM));
                }
                Assert.AreEqual(orbit.PeriapsisRadiusM, orbit.StateAt(orbit.PeriapsisUt).Position.Length, 1e-3);
            }
        }
    }
}
