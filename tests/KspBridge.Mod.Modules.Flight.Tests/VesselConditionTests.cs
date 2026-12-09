using Microsoft.VisualStudio.TestTools.UnitTesting;
using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Flight.Tests
{
    [TestClass]
    public sealed class VesselConditionTests
    {
        private static PartTemperatures Part(string name, double temperature, double maxTemp, double skinTemperature = 0, double skinMaxTemp = -1)
            => new PartTemperatures(1, name, temperature, maxTemp, skinTemperature, skinMaxTemp);

        [TestMethod]
        public void Ratio_IsTheLargerOfInternalAndSkin()
        {
            TemperatureRatio? inner = VesselCondition.Ratio(600, 1200, 1000, 2400);
            Assert.AreEqual(0.5, inner.Value.Value, 1e-12);
            Assert.IsFalse(inner.Value.Skin);

            TemperatureRatio? skin = VesselCondition.Ratio(300, 1200, 1800, 2400);
            Assert.AreEqual(0.75, skin.Value.Value, 1e-12);
            Assert.IsTrue(skin.Value.Skin);

            TemperatureRatio? tie = VesselCondition.Ratio(600, 1200, 1200, 2400);
            Assert.AreEqual(0.5, tie.Value.Value, 1e-12);
            Assert.IsFalse(tie.Value.Skin);
        }

        [TestMethod]
        public void Ratio_LeavesOutTheSideWithoutALimit()
        {
            TemperatureRatio? skinOnly = VesselCondition.Ratio(5000, 0, 1800, 2400);
            Assert.AreEqual(0.75, skinOnly.Value.Value, 1e-12);
            Assert.IsTrue(skinOnly.Value.Skin);

            TemperatureRatio? innerOnly = VesselCondition.Ratio(600, 1200, 9000, -1);
            Assert.AreEqual(0.5, innerOnly.Value.Value, 1e-12);
            Assert.IsFalse(innerOnly.Value.Skin);
        }

        [TestMethod]
        public void Ratio_IsMissingWhenNoLimitIsAboveZero()
        {
            Assert.IsNull(VesselCondition.Ratio(500, 0, 500, 0));
            Assert.IsNull(VesselCondition.Ratio(500, -1, 500, -1));
            Assert.IsNull(VesselCondition.Ratio(500, 0, 500, -1));
        }

        [TestMethod]
        public void Hottest_PicksTheLargestRatio()
        {
            List<PartTemperatures> parts = new List<PartTemperatures> { Part("a", 360, 1200), Part("b", 744, 1200), Part("c", 492, 1200) };

            PartTemperatures? hottest = VesselCondition.Hottest(parts);

            Assert.AreEqual("b", hottest.Value.Name);
            Assert.AreEqual(0.62, hottest.Value.Ratio.Value.Value, 1e-12);
            Assert.IsNull(VesselCondition.Hottest(new List<PartTemperatures>()));
        }

        [TestMethod]
        public void Hottest_SkipsPartsWithoutARatio()
        {
            PartTemperatures d = Part("d", 99999, 0, 99999, 0);
            List<PartTemperatures> parts = new List<PartTemperatures> { Part("a", 360, 1200), Part("b", 744, 1200), Part("c", 492, 1200), d };

            Assert.AreEqual("b", VesselCondition.Hottest(parts).Value.Name);
            Assert.IsNull(VesselCondition.Hottest(new List<PartTemperatures> { d }));
        }

        [TestMethod]
        public void AngularRate_IsTheMagnitudeInDegreesPerSecond()
        {
            Assert.AreEqual(90.0, VesselCondition.AngularRateDps(new Vec(0, Math.PI / 2, 0)), 1e-9);
            Assert.AreEqual(286.4788975654116, VesselCondition.AngularRateDps(new Vec(3, 0, 4)), 1e-9);
        }

        [TestMethod]
        public void AngleOfAttack_IsMissingBelow1MetrePerSecond()
        {
            Vec nose = new Vec(0, 1, 0);

            Assert.IsNull(VesselCondition.AngleOfAttackDeg(nose, new Vec(0, 0.999, 0)));
            Assert.AreEqual(0.0, VesselCondition.AngleOfAttackDeg(nose, new Vec(0, 1, 0)).Value, 1e-9);
            Assert.AreEqual(45.0, VesselCondition.AngleOfAttackDeg(nose, new Vec(1, 1, 0)).Value, 1e-9);
        }
    }
}
