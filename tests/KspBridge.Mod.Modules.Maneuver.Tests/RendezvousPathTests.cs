using KspBridge.Mod.Modules.Maneuver;
using KspBridge.Mod.Modules.Target;
using Microsoft.VisualStudio.TestTools.UnitTesting;

namespace KspBridge.Mod.Modules.Maneuver.Tests
{
    [TestClass]
    public sealed class RendezvousPathTests
    {
        private const double Floor = TestConic.Radius + TestConic.AtmosphereM;

        /// <summary>Periapsis at 50 km and apoapsis at 200 km; at the periapsis at time 0.</summary>
        private static readonly TestConic Low = TestConic.Of(650000, 150000.0 / 1450000);

        private static bool Holds(TestConic conic, double fromUt, double toUt)
        {
            OrbitTrack track = new OrbitTrack(conic.StateAt, conic.PeriapsisRadiusM, conic.ApoapsisRadiusM, conic.PeriodS,
                conic.PeriapsisUt, TestConic.Mu);
            return RendezvousPath.Holds(track, fromUt, toUt, Floor);
        }

        [TestMethod]
        public void RefusesASpanThatPassesALowPeriapsis()
        {
            double period = Low.PeriodS.Value;
            Assert.IsFalse(Holds(Low, period / 2, period * 1.5));
        }

        [TestMethod]
        public void AcceptsASpanThatStaysHigh()
        {
            double period = Low.PeriodS.Value;
            Assert.IsTrue(Holds(Low, period * 0.35, period * 0.65));
        }

        [TestMethod]
        public void RefusesASpanWithOneEndLow()
        {
            double period = Low.PeriodS.Value;
            Assert.IsFalse(Holds(Low, period * 0.5, period * 0.95));
            Assert.IsFalse(Holds(Low, period * 1.05, period * 1.5));
        }

        [TestMethod]
        public void RefusesAHyperbolaPassingALowPeriapsis()
        {
            Assert.IsFalse(Holds(TestConic.Of(650000, 1.5), -600, 600));
            Assert.IsTrue(Holds(TestConic.Of(650000, 1.5), 300, 900));
        }

        [TestMethod]
        public void AcceptsAnyOrbitWhosePeriapsisIsHigh()
        {
            Assert.IsTrue(Holds(TestConic.Circle(100000), 0, 100000));
        }
    }
}
