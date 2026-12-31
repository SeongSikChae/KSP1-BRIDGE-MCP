using KspBridge.Mod.Core;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Tower.Tests
{
    [TestClass]
    public sealed class TowerArgsTests
    {
        [TestMethod]
        public void RejectsBadTowerAndPartId()
        {
            foreach (string body in new[] { "{}", "{\"tower\":0}", "{\"tower\":3}", "{\"tower\":1.5}", "{\"tower\":\"1\"}" })
                AssertRejected(() => TowerArgs.Tower(Json.ParseObject(body)), "tower", body);
            foreach (string body in new[]
            {
                "{}", "{\"part_id\":-1}", "{\"part_id\":1.5}", "{\"part_id\":4294967296}", "{\"part_id\":\"7\"}",
            })
                AssertRejected(() => TowerArgs.PartId(Json.ParseObject(body)), "part_id", body);

            Dictionary<string, object> good = Json.ParseObject("{\"tower\":2,\"part_id\":4294967295}");
            Assert.AreEqual(2, TowerArgs.Tower(good));
            Assert.AreEqual(uint.MaxValue, TowerArgs.PartId(good));
            Assert.AreEqual(0u, TowerArgs.PartId(Json.ParseObject("{\"part_id\":0}")));
        }

        private static void AssertRejected(Action read, string argument, string body)
        {
            BridgeException refused = Assert.ThrowsExactly<BridgeException>(read, body);
            Assert.AreEqual("bad_request", refused.Code, body);
            Assert.Contains("'" + argument + "'", refused.Message, body);
        }
    }
}
