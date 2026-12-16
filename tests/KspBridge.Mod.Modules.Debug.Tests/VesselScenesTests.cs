using Microsoft.VisualStudio.TestTools.UnitTesting;

namespace KspBridge.Mod.Modules.Debug.Tests
{
    [TestClass]
    public sealed class VesselScenesTests
    {
        [TestMethod]
        public void SpaceCenterAndFlight_AreAccepted()
        {
            Assert.IsTrue(VesselScenes.Accepts("SPACECENTER"));
            Assert.IsTrue(VesselScenes.Accepts("FLIGHT"));
        }

        [TestMethod]
        public void OtherScenesAndEmptyNames_AreNotAccepted()
        {
            foreach (string scene in new[] { "TRACKSTATION", "EDITOR", "MAINMENU", "LOADING", "", null })
                Assert.IsFalse(VesselScenes.Accepts(scene), "scene: " + (scene ?? "null"));
        }

        [TestMethod]
        public void RefusalMessage_NamesToolCurrentSceneAndBothAcceptedScenes()
        {
            string message = VesselScenes.RefusalMessage("fly_vessel", "EDITOR");
            StringAssert.Contains(message, "fly_vessel");
            StringAssert.Contains(message, "EDITOR");
            StringAssert.Contains(message, "SPACECENTER");
            StringAssert.Contains(message, "FLIGHT");
        }
    }
}
