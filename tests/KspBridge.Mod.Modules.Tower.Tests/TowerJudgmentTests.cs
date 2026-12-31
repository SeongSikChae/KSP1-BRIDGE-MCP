using Microsoft.VisualStudio.TestTools.UnitTesting;

namespace KspBridge.Mod.Modules.Tower.Tests
{
    [TestClass]
    public sealed class TowerJudgmentTests
    {
        [TestMethod]
        public void Limits_IncludeTheBoundaries()
        {
            foreach (double height in new double[] { 0, 2 })
                Assert.IsTrue(TowerJudgment.IsWithinLimits(new CatchMeasure(height, 1.7, 1.7, 5)), "height " + height);
            foreach (double height in new[] { -0.01, 2.01 })
                Assert.IsFalse(TowerJudgment.IsWithinLimits(new CatchMeasure(height, 1.7, 1.7, 5)), "height " + height);
        }
    }
}
