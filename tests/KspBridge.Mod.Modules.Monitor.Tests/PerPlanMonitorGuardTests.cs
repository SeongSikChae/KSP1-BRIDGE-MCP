using KspBridge.Mod.Core;
using KspBridge.Mod.Core.Tests;
using KspBridge.Mod.Modules.Flight;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System;
using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Modules.Monitor.Tests
{
    /// <summary>The monitor and touchdown guards run by the real Coordinator: plan 1 on the active vessel A, plan 2 on vessel B.</summary>
    [TestClass]
    public sealed class PerPlanMonitorGuardTests
    {
        private const uint IdA = 11;
        private const uint IdB = 22;
        private const uint IdC = 33;
        private const uint PartB = 201;

        private FakePlanWorld world;
        private FakePlanVessel a;
        private FakePlanVessel b;
        private double ut;
        private EventLog events;
        private GuardRegistry guards;
        private Coordinator coordinator;
        private int plan1;
        private int plan2;
        private long mark;

        /// <summary>What the fake reader changes from the normal frame of a vessel.</summary>
        private Vessel hot;
        private Vessel spinning;
        private Vessel pitched;

        [TestInitialize]
        public void Init()
        {
            world = new FakePlanWorld();
            a = world.Active;
            a.Id = IdA;
            a.Vessel = new Vessel();
            b = Add(IdB, PartB);
            ut = 99;
            events = new EventLog(() => ut);
            StepRegistry registry = new StepRegistry();
            registry.Add(new IdleStepType());
            guards = new GuardRegistry();
            coordinator = new Coordinator(registry, events, () => ut, world, () => null, () => 1, guards);
        }

        private FakePlanVessel Add(uint id, params uint[] partIds)
        {
            FakePlanVessel vessel = world.AddVessel("vessel " + id, partIds);
            vessel.Id = id;
            vessel.Vessel = new Vessel();
            return vessel;
        }

        private MonitorFrame Read(Vessel vessel) => new MonitorFrame(
            ut,
            false,
            new[] { new PartTemperatures(1, "a", ReferenceEquals(vessel, hot) ? 960 : 500, 1000, 0, -1) },
            ReferenceEquals(vessel, spinning) ? 100 : 0,
            ReferenceEquals(vessel, pitched) ? 40 : 0,
            10,
            100);

        private void SubmitPlans(string abortOn = "")
        {
            plan1 = Submit("{" + abortOn + "\"steps\":[{\"type\":\"idle\"}]}");
            plan2 = Submit("{\"part_id\":" + PartB + "," + abortOn + "\"steps\":[{\"type\":\"idle\"}]}");
            coordinator.FixedUpdate();
            mark = events.LastSeq;
        }

        private void SubmitWatchedPlans(string abortOn = "")
        {
            guards.Add(MonitorGuard.Keys, 0, MonitorModule.MonitorGuards(events, Read));
            SubmitPlans(abortOn);
        }

        private int Submit(string plan) => (int)coordinator.Submit(Json.ParseObject(plan), replace: false)["id"];

        private void FrameAt(double at)
        {
            ut = at;
            coordinator.FixedUpdate();
        }

        private FakePlanVessel VesselOf(uint id) => id == IdA ? a : b;

        private int PlanOf(uint id) => id == IdA ? plan1 : plan2;

        private List<Dictionary<string, object>> SinceMark() => events.Since(mark, 1000);

        private static Dictionary<string, object> Data(Dictionary<string, object> evt) => (Dictionary<string, object>)evt["data"];

        private int[] RunningIds()
            => coordinator.PlanListWithProgress().Cast<Dictionary<string, object>>()
                .Where(p => (string)p["state"] == "running").Select(p => (int)p["id"]).ToArray();

        /// <summary>Only <paramref name="planId"/> ended, with <paramref name="reason"/>, and only it left events.</summary>
        private void AssertOnlyEnded(int planId, string reason)
        {
            CollectionAssert.AreEqual(new[] { planId == plan1 ? plan2 : plan1 }, RunningIds());
            Assert.IsTrue(SinceMark().All(e => Equals(e["plan_id"], planId)));
            Assert.AreEqual(reason, Data(SinceMark().Single(e => (string)e["type"] == "plan_aborted"))["end_reason"]);
        }

        private void AssertBothRunning()
        {
            CollectionAssert.AreEqual(new[] { plan1, plan2 }, RunningIds());
            Assert.AreEqual(0, SinceMark().Count);
        }

        /// <summary>The one event of <paramref name="type"/> after the mark is of <paramref name="planId"/>.</summary>
        private Dictionary<string, object> AssertRecorded(string type, int planId)
        {
            Dictionary<string, object> evt = SinceMark().Single(e => (string)e["type"] == type);
            Assert.AreEqual(planId, evt["plan_id"]);
            return evt;
        }

        [TestMethod]
        [DataRow(IdA)]
        [DataRow(IdB)]
        public void Overheat_EndsOnlyThePlanOfThatVessel(uint faulty)
        {
            SubmitWatchedPlans();

            hot = VesselOf(faulty).Vessel;
            coordinator.FixedUpdate();

            AssertOnlyEnded(PlanOf(faulty), "overheat");
            AssertRecorded("overheat_warning", PlanOf(faulty));
            AssertRecorded("overheat_critical", PlanOf(faulty));
        }

        [TestMethod]
        [DataRow(IdA)]
        [DataRow(IdB)]
        public void Tumble_EndsOnlyThePlanOfThatVessel(uint faulty)
        {
            SubmitWatchedPlans("\"abort_on\":{\"tumble\":true},");

            spinning = VesselOf(faulty).Vessel;
            FrameAt(100);
            FrameAt(100.6);

            AssertOnlyEnded(PlanOf(faulty), "tumble");
            Assert.AreEqual("enter", Data(AssertRecorded("tumble_warning", PlanOf(faulty)))["phase"]);
        }

        [TestMethod]
        [DataRow(IdA)]
        [DataRow(IdB)]
        public void Flip_EndsOnlyThePlanOfThatVessel(uint faulty)
        {
            SubmitWatchedPlans("\"abort_on\":{\"flip\":true},");

            pitched = VesselOf(faulty).Vessel;
            FrameAt(100);
            FrameAt(101.1);

            AssertOnlyEnded(PlanOf(faulty), "flip");
            Assert.AreEqual("enter", Data(AssertRecorded("flip_warning", PlanOf(faulty)))["phase"]);
        }

        [TestMethod]
        [DataRow(IdC)]
        [DataRow(IdB)]
        public void Overheat_FollowsThePlanPartToItsNewVessel(uint faulty)
        {
            FakePlanVessel c = Add(IdC);
            SubmitWatchedPlans();

            world.MoveParts(c, PartB);
            hot = faulty == IdC ? c.Vessel : b.Vessel;
            coordinator.FixedUpdate();

            if (faulty == IdC)
                AssertOnlyEnded(plan2, "overheat");
            else
                AssertBothRunning();
        }

        [TestMethod]
        public void Touchdown_IsRecordedForThePlanOfTheLandingVessel()
        {
            string situationB = "FLYING";
            TouchdownFrame ReadTouchdown(Vessel vessel) => ReferenceEquals(vessel, b.Vessel)
                ? new TouchdownFrame(situationB, "Kerbin", 2, 20, 6, -7)
                : new TouchdownFrame("FLYING", "Kerbin", 1, 10, 3, -4);
            guards.Add(TouchdownGuard.NoOptions, 0, MonitorModule.TouchdownGuards(events, ReadTouchdown));
            SubmitPlans();

            coordinator.FixedUpdate();
            situationB = "LANDED";
            coordinator.FixedUpdate();

            Dictionary<string, object> data = Data(AssertRecorded("touchdown", plan2));
            Assert.AreEqual("LANDED", data["situation"]);
            Assert.AreEqual(2.0, data["latitude_deg"]);
            Assert.AreEqual(20.0, data["longitude_deg"]);
            Assert.AreEqual(6.0, data["surface_mps"]);
            Assert.AreEqual(-7.0, data["vertical_mps"]);
            CollectionAssert.AreEqual(new[] { plan1, plan2 }, RunningIds());
        }

        /// <summary>A step that never ends.</summary>
        private sealed class IdleStepType : IStepType
        {
            public string Name => "idle";

            public string Describe() => "test step";

            public IStepRun Create(Dictionary<string, object> parameters) => new IdleRun();
        }

        private sealed class IdleRun : IStepRun
        {
            public void Begin(StepContext context)
            {
            }

            public StepResult Judge(StepContext context) => StepResult.Running;

            public void Control(FlightCtrlState state, StepContext context)
            {
            }

            public void End(string reason)
            {
            }
        }
    }
}
