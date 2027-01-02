using KspBridge.Mod.Core;
using KspBridge.Mod.Modules.Ascent;
using KspBridge.Mod.Modules.Control;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Ascent.Tests
{
    [TestClass]
    public sealed class AutoStagerTests
    {
        [TestMethod]
        public void OnRails_PostponesStaging()
        {
            EventLog events = new EventLog(() => 0);
            AutoStager stager = new AutoStager(events, 1);
            int attempts = 0;
            Func<object, StageAttempt> activate = _ =>
            {
                attempts++;
                return new StageAttempt();
            };

            for (int i = 0; i < 3; i++)
                Assert.IsNull(stager.Tick(10 + i * 0.02, StageReason.NoRunningEngine, true, (object)null, activate));
            Assert.AreEqual(0, attempts);
            Assert.AreEqual(0, stager.Count);
            Assert.AreEqual(0, events.Since(0, 1000).Count);

            stager.Tick(10.06, StageReason.NoRunningEngine, false, (object)null, activate);

            Assert.AreEqual(1, attempts);
        }

        [TestMethod]
        public void PublicTick_PostponesStagingOfAnyVesselOnRails()
        {
            EventLog events = new EventLog(() => 0);
            AutoStager stager = new AutoStager(events, 1);
            Vessel vessel = new Vessel { packed = true, parts = new List<Part>() };

            Assert.IsNull(stager.Tick(10, StageReason.NoRunningEngine, vessel));
            Assert.AreEqual(0, stager.Count);
            Assert.AreEqual(0, events.Since(0, 1000).Count);

            vessel.packed = false;

            // A vessel without parts has no stage to activate, so the attempt shows as this failure.
            Assert.AreEqual("automatic staging failed: no stages left",
                stager.Tick(10.02, StageReason.NoRunningEngine, vessel));
        }
    }
}
