using KspBridge.Mod.Core;
using KspBridge.Mod.Modules.Ascent;
using Microsoft.VisualStudio.TestTools.UnitTesting;

namespace KspBridge.Mod.Modules.Ascent.Tests
{
    [TestClass]
    public sealed class AscendStepDescriptionTests
    {
        private static string Description() => new AscendStepType(new EventLog(() => 0)).Describe();

        [TestMethod]
        public void TheLimitIsDescribedAsPullingTheTarget()
        {
            StringAssert.Contains(Description(),
                "above 1 kPa the target direction is pulled to within the angle of attack limit (max_aoa_deg x max(1, 10 / q)) of the surface velocity");
        }

        [TestMethod]
        public void WhileOverTheLimitTheDescriptionSaysSurfaceVelocity()
        {
            StringAssert.Contains(Description(),
                "while the angle of attack is over that limit the target direction is the surface velocity direction");
        }

        [TestMethod]
        public void TheDescriptionDoesNotSayTheAngleIsKeptWithinTheLimit()
        {
            string description = Description();
            StringAssert.Contains(description, "the limit applies to the target direction, not to the angle of attack itself");
            Assert.IsFalse(description.Contains("kept within"), "kept within");
            Assert.IsFalse(description.Contains("stays within"), "stays within");
        }
    }
}
