using Microsoft.VisualStudio.TestTools.UnitTesting;
using System.Collections.Generic;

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
            pairing.Announce(activeVesselId, DockerVessel, NodeVessel, other => new DockingValues("vessel " + other, 0.15));
            return pairing;
        }

        [TestMethod]
        public void ActiveDockerSideChangesTheActiveVessel()
        {
            Dictionary<string, object> data = Announced(DockerVessel).Couple(From, To).ToEvent();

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
            Dictionary<string, object> data = Announced(NodeVessel).Couple(From, To).ToEvent();

            Assert.AreEqual(NodePart, data["part_id"]);
            Assert.AreEqual(DockerPart, data["other_part_id"]);
            Assert.AreEqual(DockerVessel, data["other_vessel_id"]);
            Assert.AreEqual("vessel 11", data["other_vessel"]);
            Assert.IsFalse((bool)data["active_vessel_changed"]);
        }

        [TestMethod]
        public void DockingOfTwoOtherVesselsIsNone() => Assert.IsNull(Announced(33).Couple(From, To));

        [TestMethod]
        public void PartsJoinedWithoutADockingAreNone() => Assert.IsNull(new DockedPairing().Couple(From, To));

        [TestMethod]
        public void PartsOfOtherVesselsDoNotCompleteTheDocking()
        {
            DockedPairing pairing = Announced(DockerVessel);

            Assert.IsNull(pairing.Couple(From, new CoupledPart(33, 333)));
            Assert.IsNull(pairing.Couple(new CoupledPart(33, 333), To));
            Assert.IsNotNull(pairing.Couple(From, To));
        }

        [TestMethod]
        public void ADockingIsGivenOnce()
        {
            DockedPairing pairing = Announced(DockerVessel);
            pairing.Couple(From, To);

            Assert.IsNull(pairing.Couple(From, To));
        }

        [TestMethod]
        public void ALaterDockingElsewhereForgetsTheEarlierOne()
        {
            DockedPairing pairing = Announced(DockerVessel);
            pairing.Announce(DockerVessel, 33, 44, other => null);

            Assert.IsNull(pairing.Couple(From, To));
        }
    }
}
