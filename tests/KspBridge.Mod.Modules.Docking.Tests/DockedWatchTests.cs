using KspBridge.Mod.Core;
using KspBridge.Mod.Core.Tests;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System;
using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Modules.Docking.Tests
{
    /// <summary>Docking with plans run by the real Coordinator: vessel A is active, B and C are not.</summary>
    [TestClass]
    public class DockedWatchTests
    {
        private const uint IdA = 11;
        private const uint IdB = 22;
        private const uint IdC = 33;
        private const uint PlanPartB = 201;
        private const uint PlanPartC = 301;
        private const uint PortA = 111;
        private const uint PortB = 222;
        private const uint PortC = 333;

        private readonly EventLog events = new EventLog(() => 1000);
        private readonly List<string> logged = new List<string>();
        private readonly FakePlanWorld world = new FakePlanWorld();
        private readonly Coordinator coordinator;
        private readonly DockedWatch watch;

        public DockedWatchTests()
        {
            world.Active.Id = IdA;
            world.Active.Vessel = new Vessel();
            Add(IdB, PlanPartB);
            Add(IdC, PlanPartC);
            StepRegistry steps = new StepRegistry();
            steps.Add(new ApproachTestPlan.IdleStepType());
            coordinator = new Coordinator(steps, events, () => 1000, world, () => null, () => 1);
            watch = new DockedWatch(coordinator, events, logged.Add);
        }

        private void Add(uint id, uint partId)
        {
            FakePlanVessel vessel = world.AddVessel("vessel " + id, partId);
            vessel.Id = id;
            vessel.Vessel = new Vessel();
        }

        private int Submit(uint? partId = null)
            => (int)coordinator.Submit(Json.ParseObject("{\"steps\":[{\"type\":\"idle\"}]"
                + (partId.HasValue ? ",\"part_id\":" + partId : "") + "}"), replace: false)["id"];

        private void Dock(uint dockerVessel, uint dockerPort, uint nodeVessel, uint nodePort,
            Func<uint, uint, DockingValues> readValues = null)
        {
            watch.VesselsDocking(IdA, dockerVessel, nodeVessel,
                readValues ?? ((own, other) => new DockingValues("vessel " + other, 0.15)));
            watch.PartsCoupling(new CoupledPart(dockerVessel, dockerPort), new CoupledPart(nodeVessel, nodePort));
        }

        private List<Dictionary<string, object>> Recorded(string type)
            => events.Since(0, 1000).Where(e => (string)e["type"] == type).ToList();

        private static Dictionary<string, object> Data(Dictionary<string, object> evt) => (Dictionary<string, object>)evt["data"];

        private int[] RunningIds()
            => coordinator.PlanListWithProgress().Cast<Dictionary<string, object>>()
                .Where(p => (string)p["state"] == "running").Select(p => (int)p["id"]).ToArray();

        private void AssertDocked(int planId, uint port, uint otherPort, uint otherVessel, bool activeVesselChanged)
        {
            Dictionary<string, object> docked = Recorded("docked").Single(e => Equals(e["plan_id"], planId));
            Dictionary<string, object> aborted = Recorded("plan_aborted").Single(e => Equals(e["plan_id"], planId));
            Assert.IsTrue((long)docked["seq"] < (long)aborted["seq"]);
            Assert.AreEqual("docked", Data(aborted)["end_reason"]);
            Assert.AreEqual("the vessel docked to vessel " + otherVessel, Data(aborted)["detail"]);
            Assert.AreEqual(port, Data(docked)["part_id"]);
            Assert.AreEqual(otherPort, Data(docked)["other_part_id"]);
            Assert.AreEqual(otherVessel, Data(docked)["other_vessel_id"]);
            Assert.AreEqual("vessel " + otherVessel, Data(docked)["other_vessel"]);
            Assert.AreEqual(0.15, Data(docked)["relative_speed_mps"]);
            Assert.AreEqual(activeVesselChanged, Data(docked)["active_vessel_changed"]);
        }

        [TestMethod]
        [DataRow(true)]
        [DataRow(false)]
        public void DockingEndsBothPlans(bool activeIsDocker)
        {
            int planA = Submit();
            int planB = Submit(PlanPartB);
            coordinator.FixedUpdate();

            if (activeIsDocker)
                Dock(IdA, PortA, IdB, PortB);
            else
                Dock(IdB, PortB, IdA, PortA);

            Assert.AreEqual(0, RunningIds().Length);
            Assert.AreEqual(2, Recorded("docked").Count);
            AssertDocked(planA, PortA, PortB, IdB, activeIsDocker);
            AssertDocked(planB, PortB, PortA, IdA, activeIsDocker);
        }

        [TestMethod]
        public void DockingOfTwoInactiveVessels_EndsOnlyTheirPlans()
        {
            int planA = Submit();
            int planB = Submit(PlanPartB);
            int planC = Submit(PlanPartC);
            coordinator.FixedUpdate();
            long mark = events.LastSeq;

            Dock(IdB, PortB, IdC, PortC);

            CollectionAssert.AreEqual(new[] { planA }, RunningIds());
            Assert.AreEqual(2, Recorded("docked").Count);
            AssertDocked(planB, PortB, PortC, IdC, false);
            AssertDocked(planC, PortC, PortB, IdB, false);
            Assert.IsFalse(events.Since(mark, 1000).Any(e => Equals(e["plan_id"], planA)));
        }

        [TestMethod]
        public void DockingWithAPlanOnOneSideOnly()
        {
            int planA = Submit();
            coordinator.FixedUpdate();

            Dock(IdB, PortB, IdA, PortA);

            Assert.AreEqual(1, Recorded("docked").Count);
            AssertDocked(planA, PortA, PortB, IdB, false);
        }

        [TestMethod]
        public void DockingWithoutAPlanRecordsNothing()
        {
            Dock(IdA, PortA, IdB, PortB);

            Assert.AreEqual(0, events.Since(0, 1000).Count);
        }

        [TestMethod]
        public void DockingAfterThePlanEndedRecordsNothing()
        {
            Submit();
            coordinator.Abort(EndReasons.PlannerAbort, null);
            long last = events.LastSeq;

            Dock(IdA, PortA, IdB, PortB);

            Assert.AreEqual(last, events.LastSeq);
        }

        [TestMethod]
        public void UnreadableVesselsStillEndThePlanAsDocked()
        {
            int planA = Submit();
            int planB = Submit(PlanPartB);
            coordinator.FixedUpdate();

            Dock(IdA, PortA, IdB, PortB, (own, other) => throw new InvalidOperationException("gone"));

            Assert.AreEqual(0, RunningIds().Length);
            CollectionAssert.AreEquivalent(new[] { planA, planB },
                Recorded("plan_aborted").Where(e => (string)Data(e)["end_reason"] == "docked")
                    .Select(e => (int)e["plan_id"]).ToArray());
            Assert.AreEqual(0, Recorded("docked").Count);
            Assert.AreEqual(2, logged.Count);
            Assert.IsTrue(logged.All(line => line.Contains("gone")));
        }
    }
}
