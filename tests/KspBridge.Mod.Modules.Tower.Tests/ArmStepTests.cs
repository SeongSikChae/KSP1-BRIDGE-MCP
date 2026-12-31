using Microsoft.VisualStudio.TestTools.UnitTesting;

namespace KspBridge.Mod.Modules.Tower.Tests
{
    [TestClass]
    public sealed class ArmStepTests
    {
        private const double FrameS = 0.02;
        private const double FastStepM = 10 * FrameS;
        private const double SlowStepM = 2 * FrameS;
        private const double Exactly = 1e-9;

        [TestMethod]
        public void StopsBeforeOverlapping_AndReachesPastTheCenter()
        {
            AssertStep(ArmMotion.Close(4, 1, FrameS), 4 - FastStepM, touching: false);
            AssertStep(ArmMotion.Close(4, 0.4, FrameS), 4 - SlowStepM, touching: false);

            double reached = SlowStepM + 0.05;
            AssertStep(ArmMotion.Close(4, reached, FrameS), 4 - (reached + 0.005), touching: true);

            // 2.9 m past the middle, still before the inner end 3 m past it.
            AssertStep(ArmMotion.Close(-2.9, 0.05, FrameS), -2.955, touching: true);
        }

        private static void AssertStep(ArmStep step, double faceM, bool touching)
        {
            Assert.AreEqual(faceM, step.FaceM, Exactly);
            Assert.AreEqual(touching, step.IsTouching);
        }
    }
}
