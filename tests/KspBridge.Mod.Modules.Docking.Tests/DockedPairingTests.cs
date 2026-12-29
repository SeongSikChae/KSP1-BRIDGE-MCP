using Microsoft.VisualStudio.TestTools.UnitTesting;
using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Modules.Docking.Tests
{
    [TestClass]
    public class DockedPairingTests
    {
        private const uint DockerVessel = 11;
        private const uint NodeVessel = 22;
        private const uint DockerPart = 111;
        private const uint NodePart = 222;

        private static readonly CoupledPart From = new CoupledPart(DockerVessel, DockerPart);
        private static readonly CoupledPart To = new CoupledPart(NodeVessel, NodePart);

        private static DockedPairing Announced(uint activeVesselId)
        {
            DockedPairing pairing = new DockedPairing();
            pairing.Announce(activeVesselId, DockerVessel, NodeVessel,
                (own, other) => new DockingValues("vessel " + other, 0.15));
            return pairing;
        }

        private static Dictionary<string, object> EventOf(IReadOnlyList<Docking> sides, uint vesselId)
            => sides.Single(side => side.VesselId == vesselId).ToEvent();

        [TestMethod]
        public void ActiveDockerSideChangesTheActiveVessel()
        {
            Dictionary<string, object> data = EventOf(Announced(DockerVessel).Couple(From, To), DockerVessel);

            Assert.AreEqual(DockerPart, data["part_id"]);
            Assert.AreEqual(NodePart, data["other_part_id"]);
            Assert.AreEqual(NodeVessel, data["other_vessel_id"]);
            Assert.AreEqual("vessel 22", data["other_vessel"]);
            Assert.AreEqual(0.15, data["relative_speed_mps"]);
            Assert.IsTrue((bool)data["active_vessel_changed"]);
        }

        [TestMethod]
        public void ActiveNodeSideKeepsTheActiveVessel()
        {
            Dictionary<string, object> data = EventOf(Announced(NodeVessel).Couple(From, To), NodeVessel);

            Assert.AreEqual(NodePart, data["part_id"]);
            Assert.AreEqual(DockerPart, data["other_part_id"]);
            Assert.AreEqual(DockerVessel, data["other_vessel_id"]);
            Assert.AreEqual("vessel 11", data["other_vessel"]);
            Assert.IsFalse((bool)data["active_vessel_changed"]);
        }

        [TestMethod]
        public void DockingOfTwoOtherVesselsGivesBothSides_WithoutAChangeOfTheActiveVessel()
        {
            IReadOnlyList<Docking> sides = Announced(33).Couple(From, To);

            CollectionAssert.AreEquivalent(new[] { DockerVessel, NodeVessel }, sides.Select(side => side.VesselId).ToArray());
            Assert.IsFalse((bool)EventOf(sides, DockerVessel)["active_vessel_changed"]);
            Assert.IsFalse((bool)EventOf(sides, NodeVessel)["active_vessel_changed"]);
        }

        [TestMethod]
        public void PartsJoinedWithoutADockingAreNone() => Assert.AreEqual(0, new DockedPairing().Couple(From, To).Count);

        [TestMethod]
        public void PartsOfOtherVesselsDoNotCompleteTheDocking()
        {
            DockedPairing pairing = Announced(DockerVessel);

            Assert.AreEqual(0, pairing.Couple(From, new CoupledPart(33, 333)).Count);
            Assert.AreEqual(0, pairing.Couple(new CoupledPart(33, 333), To).Count);
            Assert.AreEqual(2, pairing.Couple(From, To).Count);
        }

        [TestMethod]
        public void ADockingIsGivenOnce()
        {
            DockedPairing pairing = Announced(DockerVessel);
            pairing.Couple(From, To);

            Assert.AreEqual(0, pairing.Couple(From, To).Count);
        }

        [TestMethod]
        public void ALaterDockingElsewhereForgetsTheEarlierOne()
        {
            DockedPairing pairing = Announced(DockerVessel);
            pairing.Announce(DockerVessel, 33, 44, (own, other) => null);

            Assert.AreEqual(0, pairing.Couple(From, To).Count);
        }
    }
}
