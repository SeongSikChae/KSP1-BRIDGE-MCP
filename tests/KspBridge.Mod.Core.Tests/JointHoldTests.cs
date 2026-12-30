using Microsoft.VisualStudio.TestTools.UnitTesting;
using System.Collections.Generic;

namespace KspBridge.Mod.Core.Tests
{
    [TestClass]
    public sealed class JointHoldTests
    {
        private const double DefaultUnloadM = 2500;
        private const float Unbreakable = float.PositiveInfinity;

        private readonly List<string> log = new List<string>();

        [TestMethod]
        public void RestoresTheGameLimits_WhenNearOrActive()
        {
            JointHold hold = new JointHold(log.Add);
            FakeJoint first = new FakeJoint { BreakForce = 100, BreakTorque = 200 };
            FakeJoint second = new FakeJoint { BreakForce = 300, BreakTorque = 400 };
            FakeJoint unbreakable = new FakeJoint { BreakForce = Unbreakable, BreakTorque = Unbreakable };
            FakeJoint[] joints = { first, second, unbreakable };

            Frame(hold, joints, active: false, distanceM: 10000);
            second.BreakForce = 500;
            second.BreakTorque = 600;
            Frame(hold, joints, active: false, distanceM: 10000);
            Frame(hold, joints, active: false, distanceM: 10000);

            foreach (FakeJoint joint in joints)
                AssertLimits(joint, Unbreakable, Unbreakable);

            Frame(hold, joints, active: false, distanceM: DefaultUnloadM);

            AssertLimits(first, 100, 200);
            AssertLimits(second, 500, 600);
            AssertLimits(unbreakable, Unbreakable, Unbreakable);
            CollectionAssert.AreEqual(
                new[] { "joint limits restored on upper: 2 joints, 0 differ from the recorded limits" }, log);

            Frame(hold, joints, active: false, distanceM: 10000);
            foreach (FakeJoint joint in joints)
                AssertLimits(joint, Unbreakable, Unbreakable);
            Frame(hold, joints, active: true, distanceM: 10000);

            AssertLimits(first, 100, 200);
            AssertLimits(second, 500, 600);
            AssertLimits(unbreakable, Unbreakable, Unbreakable);
            Assert.AreEqual(2, log.Count);
        }

        [TestMethod]
        public void HoldsOnlyFarFlyingPlanVessels()
        {
            Assert.IsFalse(JointHold.Holds(true, true, false, 10000, DefaultUnloadM), "active");
            Assert.IsFalse(JointHold.Holds(false, false, false, 10000, DefaultUnloadM), "unloaded");
            Assert.IsFalse(JointHold.Holds(false, true, true, 10000, DefaultUnloadM), "on rails");
            Assert.IsFalse(JointHold.Holds(false, true, false, DefaultUnloadM, DefaultUnloadM), "at the default unload distance");
            Assert.IsTrue(JointHold.Holds(false, true, false, DefaultUnloadM + 1, DefaultUnloadM), "beyond it");
        }

        /// <summary>One physics frame of a loaded vessel off rails that has had a plan.</summary>
        private static void Frame(JointHold hold, FakeJoint[] joints, bool active, double distanceM)
        {
            if (JointHold.Holds(active, true, false, distanceM, DefaultUnloadM))
            {
                foreach (FakeJoint joint in joints)
                    hold.Hold(7, "upper", joint);
            }
            hold.EndFrame();
        }

        private static void AssertLimits(FakeJoint joint, float force, float torque)
        {
            Assert.AreEqual(force, joint.BreakForce);
            Assert.AreEqual(torque, joint.BreakTorque);
        }

        private sealed class FakeJoint : IBreakableJoint
        {
            public bool Exists => true;
            public float BreakForce { get; set; }
            public float BreakTorque { get; set; }
        }
    }
}
