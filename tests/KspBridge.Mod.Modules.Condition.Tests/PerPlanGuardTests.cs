using KspBridge.Mod.Core;
using KspBridge.Mod.Core.Tests;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Modules.Condition.Tests
{
    /// <summary>The loss and thrust guards run by the real Coordinator: plan 1 on the active vessel A, plan 2 on vessel B.</summary>
    [TestClass]
    public sealed class PerPlanGuardTests
    {
        private const uint IdA = 11;
        private const uint IdB = 22;
        private const uint IdC = 33;
        private const uint PartB = 201;

        private static readonly EngineState Running = new EngineState { Throttle = 1, FlamedOut = 0, Operational = 1 };
        private static readonly EngineState Out = new EngineState { Throttle = 1, FlamedOut = 1, Operational = 0 };

        private readonly LossEvents losses = new LossEvents();
        private FakePlanWorld world;
        private FakePlanVessel a;
        private FakePlanVessel b;
        private EventLog events;
        private Coordinator coordinator;
        private Vessel flamedOut;
        private int plan1;
        private int plan2;
        private long mark;

        [TestInitialize]
        public void Init()
        {
            world = new FakePlanWorld();
            a = world.Active;
            a.Id = IdA;
            a.Vessel = new Vessel();
            b = Add(IdB, PartB);
            events = new EventLog(() => 100);
            StepRegistry registry = new StepRegistry();
            registry.Add(new IdleStepType());
            GuardRegistry guards = new GuardRegistry();
            guards.Add(LossGuard.Keys, 0, ConditionModule.LossGuards(losses, events));
            guards.Add(NoThrustGuard.Keys, 1,
                ConditionModule.NoThrustGuards(vessel => ReferenceEquals(vessel, flamedOut) ? Out : Running));
            coordinator = new Coordinator(registry, events, () => 100, world, () => null, () => 1, guards);
        }

        private FakePlanVessel Add(uint id, params uint[] partIds)
        {
            FakePlanVessel vessel = world.AddVessel("vessel " + id, partIds);
            vessel.Id = id;
            vessel.Vessel = new Vessel();
            return vessel;
        }

        private void SubmitPlans(string abortOn = "")
        {
            plan1 = Submit("{" + abortOn + "\"steps\":[{\"type\":\"idle\"}]}");
            plan2 = Submit("{\"part_id\":" + PartB + "," + abortOn + "\"steps\":[{\"type\":\"idle\"}]}");
            coordinator.FixedUpdate();
            mark = events.LastSeq;
        }

        private int Submit(string plan) => (int)coordinator.Submit(Json.ParseObject(plan), replace: false)["id"];

        private void SubmitNoThrustPlans() => SubmitPlans("\"abort_on\":{\"no_thrust\":true},");

        private FakePlanVessel VesselOf(uint id) => id == IdA ? a : b;

        private int PlanOf(uint id) => id == IdA ? plan1 : plan2;

        private List<Dictionary<string, object>> SinceMark() => events.Since(mark, 1000);

        private int[] RunningIds()
            => coordinator.PlanListWithProgress().Cast<Dictionary<string, object>>()
                .Where(p => (string)p["state"] == "running").Select(p => (int)p["id"]).ToArray();

        /// <summary>Only <paramref name="planId"/> ended, with <paramref name="reason"/>, and only it left events.</summary>
        private Dictionary<string, object> AssertOnlyEnded(int planId, string reason)
        {
            CollectionAssert.AreEqual(new[] { planId == plan1 ? plan2 : plan1 }, RunningIds());
            Assert.IsTrue(SinceMark().All(e => Equals(e["plan_id"], planId)));
            Dictionary<string, object> end = (Dictionary<string, object>)SinceMark()
                .Single(e => (string)e["type"] == "plan_aborted")["data"];
            Assert.AreEqual(reason, end["end_reason"]);
            return end;
        }

        private void AssertBothRunning()
        {
            CollectionAssert.AreEqual(new[] { plan1, plan2 }, RunningIds());
            Assert.AreEqual(0, SinceMark().Count);
        }

        [TestMethod]
        [DataRow(IdA)]
        [DataRow(IdB)]
        public void PartLoss_EndsOnlyThePlanOfThatVessel(uint faulty)
        {
            SubmitPlans();

            losses.PartLost(VesselOf(faulty).Vessel, 1, "tank", "exploded");
            coordinator.FixedUpdate();

            AssertOnlyEnded(PlanOf(faulty), "part_loss");
            Dictionary<string, object> lost = SinceMark().Single(e => (string)e["type"] == "parts_lost");
            Assert.AreEqual(1, ((Dictionary<string, object>)lost["data"])["count"]);
        }

        [TestMethod]
        [DataRow(IdA)]
        [DataRow(IdB)]
        public void VesselDestroyed_EndsOnlyThePlanOfThatVessel(uint faulty)
        {
            SubmitPlans();

            losses.VesselDestroyed(VesselOf(faulty).Vessel);
            coordinator.FixedUpdate();

            Dictionary<string, object> end = AssertOnlyEnded(PlanOf(faulty), "vessel_destroyed");
            Assert.AreEqual("the vessel was destroyed", end["detail"]);
        }

        [TestMethod]
        [DataRow(IdA)]
        [DataRow(IdB)]
        public void NoThrust_EndsOnlyThePlanOfThatVessel(uint faulty)
        {
            SubmitNoThrustPlans();

            flamedOut = VesselOf(faulty).Vessel;
            coordinator.FixedUpdate();

            AssertOnlyEnded(PlanOf(faulty), "no_thrust");
        }

        [TestMethod]
        public void PartLoss_OfASeparatedPart_IsNotCounted()
        {
            FakePlanVessel d = Add(44);
            SubmitPlans();

            losses.PartLost(d.Vessel, 1, "fairing", "exploded");
            coordinator.FixedUpdate();

            AssertBothRunning();
        }

        [TestMethod]
        public void PartLoss_FollowsThePlanPartBeforeTheNextFrame()
        {
            FakePlanVessel c = Add(IdC);
            SubmitPlans();

            world.MoveParts(c, PartB);
            losses.PartLost(c.Vessel, 1, "tank", "exploded");
            coordinator.FixedUpdate();

            AssertOnlyEnded(plan2, "part_loss");
        }

        [TestMethod]
        public void PartLoss_OfTheVesselLeftBehind_IsNotCounted()
        {
            FakePlanVessel c = Add(IdC);
            SubmitPlans();

            world.MoveParts(c, PartB);
            losses.PartLost(b.Vessel, 1, "tank", "exploded");
            coordinator.FixedUpdate();

            AssertBothRunning();
        }

        [TestMethod]
        [DataRow(IdC)]
        [DataRow(IdB)]
        public void NoThrust_FollowsThePlanPartToItsNewVessel(uint faulty)
        {
            FakePlanVessel c = Add(IdC);
            SubmitNoThrustPlans();

            world.MoveParts(c, PartB);
            flamedOut = faulty == IdC ? c.Vessel : b.Vessel;
            coordinator.FixedUpdate();

            if (faulty == IdC)
                AssertOnlyEnded(plan2, "no_thrust");
            else
                AssertBothRunning();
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
