using Microsoft.VisualStudio.TestTools.UnitTesting;

namespace KspBridge.Mod.Core.Tests
{
    [TestClass]
    public sealed class PhysicsRangeTests
    {
        private const double UnpackM = 200;
        private const double MaxPhysicsRate = 1;

        [TestMethod]
        [DataRow(true, false, false, 1.0, false, 5000.0, false)]
        [DataRow(true, true, false, 1.0, false, 199.9, false)]
        [DataRow(true, true, false, 1.0, false, 200.0, true)]
        [DataRow(true, true, true, 5.0, false, 1000.0, false)]   // packed by the rails warp
        [DataRow(true, true, true, 1.0, false, 1000.0, true)]    // still on rails after the warp
        [DataRow(true, true, false, 4.0, false, 1000.0, true)]   // physics warp
        [DataRow(true, true, false, 1.0, true, 1000.0, false)]   // packed along with the active vessel
        [DataRow(false, true, true, 5.0, false, 1000.0, true)]   // unloaded
        public void IsOutOfRange(bool loaded, bool packed, bool railsMode, double rate, bool activePacked, double distanceM,
            bool expected)
        {
            Assert.AreEqual(expected, PhysicsRange.IsOutOfRange(loaded, packed, railsMode, rate, MaxPhysicsRate, activePacked,
                distanceM, UnpackM));
        }
    }
}
