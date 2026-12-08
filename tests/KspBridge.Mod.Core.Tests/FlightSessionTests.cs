using Microsoft.VisualStudio.TestTools.UnitTesting;
using System.Collections.Generic;

namespace KspBridge.Mod.Core.Tests
{
    [TestClass]
    public sealed class FlightSessionTests
    {
        [TestMethod]
        public void BlockReason_WhileLoading_PointsToWaitReady()
        {
            FlightSession session = new FlightSession();
            session.Restore(new Dictionary<string, object> { ["loading"] = true, ["requested_scene"] = "FLIGHT" });

            Assert.AreEqual("scene FLIGHT is loading; call wait_ready", session.BlockReason());
        }
    }
}
