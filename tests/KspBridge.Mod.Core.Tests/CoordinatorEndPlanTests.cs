using Microsoft.VisualStudio.TestTools.UnitTesting;
using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Core.Tests
{
    /// <summary>What a module needs to end one plan: finding the plan running on a vessel and ending it.</summary>
    [TestClass]
    public sealed class CoordinatorEndPlanTests
    {
        private FakePlanWorld world;
        private EventLog events;
        private Coordinator coordinator;

        [TestInitialize]
        public void Init()
        {
            world = new FakePlanWorld();
            StepRegistry registry = new StepRegistry();
            registry.Add(new ProbeStepType());
            events = new EventLog(() => 100);
            coordinator = new Coordinator(registry, events, () => 100, world, () => null, () => 1);
        }

        private int Submit(uint? partId = null, uint? separatedFrom = null)
            => (int)coordinator.Submit(ProbeStepType.Plan(partId, separatedFrom, ProbeStepType.Step("a")), replace: false)["id"];

        private Dictionary<int, string> OpenStates()
            => coordinator.PlanListWithProgress().Cast<Dictionary<string, object>>()
                .ToDictionary(p => (int)p["id"], p => (string)p["state"]);

        [TestMethod]
        public void RunningPlanOn_GivesTheRunningPlanOfTheVessel_AndNeitherAWaitingNorAnEndedOne()
        {
            FakePlanVessel other = world.AddVessel("other", 201, 202);
            int running = Submit();
            Submit(partId: 201, separatedFrom: 202);

            Assert.AreEqual(running, coordinator.RunningPlanOn(world.Active.Id));
            Assert.IsNull(coordinator.RunningPlanOn(other.Id));

            coordinator.End(running, EndReasons.Docked, null);

            Assert.IsNull(coordinator.RunningPlanOn(world.Active.Id));
        }

        [TestMethod]
        public void End_EndsOnlyThatPlan_AndLeavesTheOtherRunningAndWaitingPlans()
        {
            world.AddVessel("second", 201);
            world.AddVessel("third", 301, 302);
            int first = Submit();
            int second = Submit(partId: 201);
            int waiting = Submit(partId: 301, separatedFrom: 302);
            coordinator.FixedUpdate();
            long mark = events.LastSeq;

            coordinator.End(second, EndReasons.Docked, "the vessel docked to other");

            CollectionAssert.AreEquivalent(new[] { first, waiting }, OpenStates().Keys.ToArray());
            Assert.AreEqual("running", OpenStates()[first]);
            Assert.AreEqual("waiting", OpenStates()[waiting]);
            Dictionary<string, object> aborted = events.Since(mark, 1000).Single();
            Assert.AreEqual("plan_aborted", aborted["type"]);
            Assert.AreEqual(second, aborted["plan_id"]);
            Assert.AreEqual("docked", ((Dictionary<string, object>)aborted["data"])["end_reason"]);
        }

        [TestMethod]
        public void End_OfAPlanThatIsNotOpen_DoesNothing()
        {
            int plan = Submit();
            coordinator.End(plan, EndReasons.Docked, null);
            long mark = events.LastSeq;

            coordinator.End(plan, EndReasons.Docked, null);
            coordinator.End(plan + 1, EndReasons.Docked, null);

            Assert.AreEqual(mark, events.LastSeq);
        }
    }
}
