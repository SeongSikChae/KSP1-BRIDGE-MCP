using KspBridge.Mod.Core;
using Microsoft.VisualStudio.TestTools.UnitTesting;

namespace KspBridge.Mod.Modules.Control.Tests
{
    [TestClass]
    public sealed class FreeControlEntryTests
    {
        [TestMethod]
        public void Enter_NotReady_IsNotReadyEvenWhenAPlanRuns()
        {
            int planChecks = 0;
            FreeControlEntry entry = new FreeControlEntry(
                () => throw BridgeException.NotReady("not in flight"),
                () =>
                {
                    planChecks++;
                    return true;
                });

            BridgeException error = Assert.ThrowsExactly<BridgeException>(() => entry.Enter());

            Assert.AreEqual("not_ready", error.Code);
            Assert.AreEqual(0, planChecks);
        }

        [TestMethod]
        public void Enter_ReadyWhileAPlanRuns_IsBadRequest()
        {
            FreeControlEntry entry = new FreeControlEntry(() => null, () => true);

            BridgeException error = Assert.ThrowsExactly<BridgeException>(() => entry.Enter());

            Assert.AreEqual("bad_request", error.Code);
        }

        [TestMethod]
        public void Enter_ReadyWithoutAPlan_ReturnsTheReadyCheckVessel()
        {
            int readyChecks = 0;
            FreeControlEntry entry = new FreeControlEntry(
                () =>
                {
                    readyChecks++;
                    return null;
                },
                () => false);

            Assert.IsNull(entry.Enter());
            Assert.AreEqual(1, readyChecks);
        }
    }
}
