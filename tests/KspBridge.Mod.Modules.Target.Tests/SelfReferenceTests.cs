using KspBridge.Mod.Modules.Flight;
using Microsoft.VisualStudio.TestTools.UnitTesting;

namespace KspBridge.Mod.Modules.Target.Tests
{
    [TestClass]
    public sealed class SelfReferenceTests
    {
        private static readonly Pose Reference = new Pose(new Vec(1, 2, 3), new Vec(0, 1, 0));

        private static PortPose Port(int moduleIndex, double x)
            => new PortPose(moduleIndex, new Pose(new Vec(x, 0, 0), new Vec(0, 0, x)));

        private static void AssertPose(Pose expected, Pose actual)
        {
            Assert.AreEqual(expected.Position, actual.Position);
            Assert.AreEqual(expected.Axis, actual.Axis);
        }

        [TestMethod]
        public void ControlPartWithoutDockingPort_UsesTheReferenceTransform()
        {
            // The game side gives no ports both for a control part without one and when there is no control part.
            AssertPose(Reference, SelfReference.Choose(new OwnControlFacts(new PortPose[0], Reference)));
        }

        [TestMethod]
        public void ControlPartWithOneDockingPort_UsesItsNode()
        {
            PortPose port = Port(2, 5);

            AssertPose(port.Node, SelfReference.Choose(new OwnControlFacts(new[] { port }, Reference)));
        }

        [TestMethod]
        public void ControlPartWithSeveralDockingPorts_UsesTheSmallestModuleNumber()
        {
            PortPose[] ports = { Port(3, 30), Port(1, 10), Port(2, 20) };

            AssertPose(ports[1].Node, SelfReference.Choose(new OwnControlFacts(ports, Reference)));
        }
    }
}
