using KspBridge.Mod.Core;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System;
using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Modules.Docking.Tests
{
    [TestClass]
    public class DockedWatchTests
    {
        private const uint DockerVessel = 11;
        private const uint NodeVessel = 22;

        private readonly EventLog events = new EventLog(() => 1000);
        private readonly List<string> logged = new List<string>();
        private readonly Coordinator coordinator;
        private readonly DockedWatch watch;

        public DockedWatchTests()
        {
            StepRegistry steps = new StepRegistry();
            steps.Add(new ApproachTestPlan.IdleStepType());
            GuardRegistry guards = new GuardRegistry();
            coordinator = new Coordinator(steps, events, () => 1000, () => null, () => null, () => 1, guards);
            watch = new DockedWatch(coordinator, events, logged.Add);
            guards.Add(watch);
        }

        private int SubmitPlan()
            => (int)coordinator.Submit(Json.ParseObject("{\"steps\":[{\"type\":\"idle\"}]}"), replace: false)["id"];

        private void Dock(Func<uint, DockingValues> readValues)
        {
            watch.VesselsDocking(DockerVessel, DockerVessel, NodeVessel, readValues);
            watch.PartsCoupling(new CoupledPart(DockerVessel, 111), new CoupledPart(NodeVessel, 222));
        }

        private List<Dictionary<string, object>> Recorded(string type)
            => events.Since(0, 1000).Where(e => (string)e["type"] == type).ToList();

        [TestMethod]
        public void DockingRecordsTheEventThenEndsThePlan()
        {
            int planId = SubmitPlan();
            coordinator.FixedUpdate();

            Dock(other => new DockingValues("Station", 0.15));

            Assert.IsFalse(coordinator.Running);
            Assert.AreEqual("docked", coordinator.LastSummary["end_reason"]);
            StringAssert.Contains((string)coordinator.LastSummary["end_detail"], "Station");
            Dictionary<string, object> docked = Recorded("docked").Single();
            Dictionary<string, object> aborted = Recorded("plan_aborted").Single();
            Assert.AreEqual(planId, docked["plan_id"]);
            Assert.IsTrue((long)docked["seq"] < (long)aborted["seq"]);
            Assert.AreEqual("Station", ((Dictionary<string, object>)docked["data"])["other_vessel"]);
        }

        [TestMethod]
        public void DockingWithoutAPlanRecordsNothing()
        {
            Dock(other => new DockingValues("Station", 0.15));

            Assert.AreEqual(0, events.Since(0, 1000).Count);
        }

        [TestMethod]
        public void DockingAfterThePlanEndedRecordsNothing()
        {
            SubmitPlan();
            coordinator.Abort(EndReasons.PlannerAbort, null);
            long last = events.LastSeq;

            Dock(other => new DockingValues("Station", 0.15));

            Assert.AreEqual(last, events.LastSeq);
        }

        [TestMethod]
        public void UnreadableVesselsStillEndThePlanAsDocked()
        {
            SubmitPlan();

            Dock(other => throw new InvalidOperationException("gone"));

            Assert.AreEqual("docked", coordinator.LastSummary["end_reason"]);
            Assert.AreEqual(0, Recorded("docked").Count);
            StringAssert.Contains(logged.Single(), "gone");
        }
    }
}
