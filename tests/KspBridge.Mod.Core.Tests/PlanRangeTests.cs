using Microsoft.VisualStudio.TestTools.UnitTesting;
using System.Linq;

namespace KspBridge.Mod.Core.Tests
{
    [TestClass]
    public sealed class PlanRangeTests
    {
        [TestMethod]
        public void Extends_TheFlyingSituations()
        {
            VesselRanges ranges = new VesselRanges();

            PlanRange.Extend(ranges);

            foreach (VesselRanges.Situation situation in
                new[] { ranges.flying, ranges.subOrbital, ranges.orbit, ranges.escaping })
            {
                Assert.AreEqual(800000f, situation.pack);
                Assert.AreEqual(800000f, situation.unpack);
                Assert.IsTrue(situation.load > 800000f, "load " + situation.load);
                Assert.IsTrue(situation.unload > situation.load, "unload " + situation.unload);
            }
        }

        [TestMethod]
        public void BeyondTheExtendedRange_IsOutOfRange()
        {
            VesselRanges ranges = new VesselRanges();
            PlanRange.Extend(ranges);

            Assert.IsFalse(PhysicsRange.IsOutOfRange(true, true, false, 1, 1, false, 799999, ranges.orbit.unpack));
            Assert.IsTrue(PhysicsRange.IsOutOfRange(true, true, false, 1, 1, false, 800001, ranges.orbit.unpack));
        }

        [TestMethod]
        public void LeavesGroundSituationsAndTheSourceAlone()
        {
            VesselRanges source = new VesselRanges();
            float[] sourceBefore = Values(source);
            VesselRanges copy = new VesselRanges(source);

            PlanRange.Extend(copy);

            CollectionAssert.AreEqual(sourceBefore, Values(source));
            CollectionAssert.AreEqual(Values(source.landed), Values(copy.landed));
            CollectionAssert.AreEqual(Values(source.splashed), Values(copy.splashed));
            CollectionAssert.AreEqual(Values(source.prelaunch), Values(copy.prelaunch));
        }

        private static float[] Values(VesselRanges ranges)
            => new[]
            {
                ranges.prelaunch, ranges.landed, ranges.splashed, ranges.flying, ranges.subOrbital, ranges.orbit, ranges.escaping,
            }.SelectMany(Values).ToArray();

        private static float[] Values(VesselRanges.Situation situation)
            => new[] { situation.load, situation.unload, situation.pack, situation.unpack };
    }
}
