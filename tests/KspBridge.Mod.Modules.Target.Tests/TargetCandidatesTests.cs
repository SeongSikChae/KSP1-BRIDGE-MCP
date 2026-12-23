using KspBridge.Mod.Modules.Flight;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Modules.Target.Tests
{
    [TestClass]
    public sealed class TargetCandidatesTests
    {
        private static readonly OwnControlFacts AtOrigin = new OwnControlFacts(new PortPose[0], new Pose(Vec.Zero, new Vec(0, 1, 0)));

        private static VesselFacts Vessel(uint id, double x = 0, bool loaded = true, PortFacts[] ports = null)
            => new VesselFacts(id, "Craft " + id, "Ship", "ORBITING", "Kerbin", loaded, new Vec(x, 0, 0),
                loaded ? ports ?? new PortFacts[0] : null);

        private static PortFacts Port(uint partId, int moduleIndex, params string[] nodeTypes)
            => new PortFacts(partId, moduleIndex, "dockingPort2", "Ready", nodeTypes);

        private static List<Dictionary<string, object>> Items(object list)
            => ((List<object>)list).Cast<Dictionary<string, object>>().ToList();

        private static List<Dictionary<string, object>> Vessels(OwnControlFacts control, params VesselFacts[] vessels)
        {
            FakeWorld world = new FakeWorld { Control = control };
            world.OtherVessels.AddRange(vessels);
            return Items(TargetCandidates.Build(world)["vessels"]);
        }

        [TestMethod]
        public void VesselItem_HasExactlyTheContractFields()
        {
            Dictionary<string, object> item = Vessels(AtOrigin, Vessel(7, 3)).Single();

            CollectionAssert.AreEquivalent(
                new[] { "id", "name", "type", "situation", "body", "loaded", "distance_m", "ports" }, item.Keys.ToArray());
            Assert.AreEqual(7u, item["id"]);
            Assert.AreEqual("Craft 7", item["name"]);
            Assert.AreEqual("Ship", item["type"]);
            Assert.AreEqual("ORBITING", item["situation"]);
            Assert.AreEqual("Kerbin", item["body"]);
            Assert.AreEqual(true, item["loaded"]);
            Assert.AreEqual(3.0, item["distance_m"]);
        }

        [TestMethod]
        public void PortItem_HasExactlyTheContractFields()
        {
            Dictionary<string, object> port = Items(Vessels(AtOrigin, Vessel(1, ports: new[] { Port(11, 2, "size1") })).Single()["ports"]).Single();

            CollectionAssert.AreEquivalent(new[] { "part_id", "module_index", "name", "state", "node_types" }, port.Keys.ToArray());
            Assert.AreEqual(11u, port["part_id"]);
            Assert.AreEqual(2, port["module_index"]);
            Assert.AreEqual("dockingPort2", port["name"]);
            Assert.AreEqual("Ready", port["state"]);
            CollectionAssert.AreEqual(new[] { "size1" }, (List<string>)port["node_types"]);
        }

        [TestMethod]
        public void Vessels_AreOrderedByDistanceThenId()
        {
            List<Dictionary<string, object>> items = Vessels(AtOrigin, Vessel(5, 300), Vessel(9, 20), Vessel(8, -100), Vessel(2, 100), Vessel(4, 500));

            CollectionAssert.AreEqual(new object[] { 9u, 2u, 8u, 5u, 4u }, items.Select(item => item["id"]).ToArray());
        }

        [TestMethod]
        public void Distance_IsMeasuredFromTheChosenOwnReference()
        {
            OwnControlFacts control = new OwnControlFacts(
                new[] { new PortPose(1, new Pose(new Vec(10, 0, 0), new Vec(0, 0, 1))) },
                new Pose(Vec.Zero, new Vec(0, 1, 0)));

            List<Dictionary<string, object>> items = Vessels(control, Vessel(1, 1), Vessel(2, 8));

            CollectionAssert.AreEqual(new object[] { 2u, 1u }, items.Select(item => item["id"]).ToArray());
            CollectionAssert.AreEqual(new object[] { 2.0, 9.0 }, items.Select(item => item["distance_m"]).ToArray());
        }

        [TestMethod]
        public void Ports_AreOrderedByPartIdThenModuleNumber()
        {
            PortFacts[] ports = { Port(20, 0), Port(3, 4), Port(20, 1), Port(3, 2) };

            List<Dictionary<string, object>> items = Items(Vessels(AtOrigin, Vessel(1, ports: ports)).Single()["ports"]);

            CollectionAssert.AreEqual(
                new[] { "3:2", "3:4", "20:0", "20:1" },
                items.Select(port => port["part_id"] + ":" + port["module_index"]).ToArray());
        }

        [TestMethod]
        public void NodeTypes_AreInOrdinalOrder()
        {
            Dictionary<string, object> port = Items(Vessels(AtOrigin, Vessel(1, ports: new[] { Port(1, 0, "size1", "Size2", "size0") })).Single()["ports"]).Single();

            CollectionAssert.AreEqual(new[] { "Size2", "size0", "size1" }, (List<string>)port["node_types"]);
        }

        [TestMethod]
        public void VesselThatIsNotLoaded_HasNullPorts()
        {
            Dictionary<string, object> item = Vessels(AtOrigin, Vessel(1, loaded: false)).Single();

            Assert.AreEqual(false, item["loaded"]);
            Assert.IsNull(item["ports"]);
        }

        [TestMethod]
        public void LoadedVesselWithoutDockingPort_HasAnEmptyPortList()
        {
            Dictionary<string, object> item = Vessels(AtOrigin, Vessel(1)).Single();

            Assert.IsEmpty((List<object>)item["ports"]);
        }

        [TestMethod]
        public void NoOtherVessel_GivesAnEmptyList()
        {
            Assert.IsEmpty(Vessels(AtOrigin));
        }
    }
}
