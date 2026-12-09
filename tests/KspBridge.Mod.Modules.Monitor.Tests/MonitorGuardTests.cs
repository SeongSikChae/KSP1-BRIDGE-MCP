using KspBridge.Mod.Core;
using KspBridge.Mod.Modules.Flight;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System;
using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Modules.Monitor.Tests
{
    [TestClass]
    public sealed class MonitorGuardTests
    {
        private static MonitorFrame Hot(double temperature)
            => new MonitorFrame(100, false, new[] { new PartTemperatures(1, "a", temperature, 1000, 0, -1) }, 0, null, 0, 0);

        [TestMethod]
        public void Options_AndPriority()
        {
            MonitorGuard guard = new MonitorGuard(new EventLog(() => 0), () => null);

            Dictionary<string, bool> options = guard.Options.ToDictionary(o => o.Key, o => o.Default);

            Assert.AreEqual(3, options.Count);
            Assert.IsTrue(options["overheat"]);
            Assert.IsFalse(options["tumble"]);
            Assert.IsFalse(options["flip"]);
            Assert.AreEqual(0, guard.Priority);
        }

        [TestMethod]
        public void Check_RecordsEventsWithThePlanId_BeforeReturningTheTrip()
        {
            EventLog log = new EventLog(() => 100);
            MonitorGuard guard = new MonitorGuard(log, () => Hot(960));
            guard.Start(7);

            GuardTrip trip = guard.Check(key => true);

            Assert.IsNotNull(trip);
            Assert.AreEqual("overheat", trip.Reason);
            List<Dictionary<string, object>> recorded = log.Since(0, 100);
            Assert.AreEqual(2, recorded.Count);
            Assert.IsTrue(recorded.All(e => (int)e["plan_id"] == 7));
            Assert.AreEqual("overheat_warning", recorded[0]["type"]);
            Assert.AreEqual("overheat_critical", recorded[1]["type"]);
            Assert.IsTrue(recorded.All(e => (string)((Dictionary<string, object>)e["data"])["phase"] == "enter"));
        }

        [TestMethod]
        public void Stop_ForgetsStates()
        {
            EventLog log = new EventLog(() => 100);
            MonitorGuard guard = new MonitorGuard(log, () => Hot(850));
            guard.Start(7);
            guard.Check(key => true);
            guard.Stop();
            guard.Start(8);

            guard.Check(key => true);

            List<Dictionary<string, object>> recorded = log.Since(0, 100);
            Assert.AreEqual(2, recorded.Count);
            Assert.AreEqual(8, recorded[1]["plan_id"]);
            Assert.AreEqual("overheat_warning", recorded[1]["type"]);
        }
    }
}
