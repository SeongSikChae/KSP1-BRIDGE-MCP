using Microsoft.VisualStudio.TestTools.UnitTesting;
using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Core.Tests
{
    [TestClass]
    public sealed class PlannedVesselsTests
    {
        private readonly Subscriptions subscriptions = new Subscriptions(null);
        private FakePlanWorld world;
        private ProbeStepType probes;
        private FakePlanRanges ranges;
        private PlannedVessels planned;
        private Coordinator coordinator;

        [TestInitialize]
        public void Init()
        {
            world = new FakePlanWorld();
            probes = new ProbeStepType();
            StepRegistry registry = new StepRegistry();
            registry.Add(probes);
            ranges = new FakePlanRanges();
            planned = new PlannedVessels(ranges);
            coordinator = new Coordinator(registry, new EventLog(() => 0), () => 0, world, () => null, () => 1, planned: planned);
        }

        [TestCleanup]
        public void Release() => subscriptions.ReleaseAll();

        [TestMethod]
        public void Records_RunningWaitingAndSplitVessels()
        {
            FakePlanVessel running = world.AddVessel("running", 1, 2);
            FakePlanVessel waiting = world.AddVessel("waiting", 10, 11);
            Submit("run", 1, null);
            Submit("wait", 10, 11);
            AssertRecorded(running, waiting);
            FakePlanVessel split = world.AddVessel("split", 1);

            coordinator.FixedUpdate();

            AssertRecorded(running, waiting, split);

            // The last step moves the part and the plan ends on the same frame.
            Init();
            world.AddVessel("running", 1, 2);
            FakePlanVessel last = null;
            probes["last"].OnBegin = _ =>
            {
                last = world.AddVessel("split", 1);
                probes["last"].Done = true;
            };
            Submit("last", 1, null);

            coordinator.FixedUpdate();

            Assert.IsFalse(coordinator.Running);
            AssertRecorded(last);

            // A step begins by moving its own plan's part, with a step still to come.
            Init();
            world.AddVessel("running", 1, 2);
            FakePlanVessel own = null;
            probes["own"].OnBegin = _ => own = world.AddVessel("split", 1);
            coordinator.Submit(ProbeStepType.Plan(1, null, ProbeStepType.Step("own"), ProbeStepType.Step("next")),
                replace: false);

            coordinator.FixedUpdate();

            AssertRecorded(own);

            // A step begins by moving the part of a waiting plan.
            Init();
            world.AddVessel("running", 1, 2);
            world.AddVessel("waiting", 10, 11);
            FakePlanVessel other = null;
            probes["mover"].OnBegin = _ => other = world.AddVessel("split", 10);
            Submit("mover", 1, null);
            Submit("wait", 10, 11);

            coordinator.FixedUpdate();

            AssertRecorded(other);
        }

        [TestMethod]
        public void DoesNotRecordVesselsWithoutAPlan()
        {
            FakePlanVessel withPlan = world.AddVessel("with plan", 1);
            FakePlanVessel without = world.AddVessel("without plan", 10);
            Submit("a", 1, null);

            coordinator.FixedUpdate();

            AssertRecorded(withPlan);
            Assert.IsFalse(planned.Contains(without.Id));
            Assert.IsFalse(planned.Contains(world.Active.Id));
            Assert.IsFalse(ranges.Extended.Contains(without));
        }

        [TestMethod]
        public void KeepsTheRecord_AfterThePlanEnds()
        {
            FakePlanVessel completed = world.AddVessel("completed", 1);
            FakePlanVessel aborted = world.AddVessel("aborted", 10);
            probes["done"].Done = true;
            Submit("done", 1, null);
            int second = Submit("running", 10, null);
            coordinator.AbortPlan(second, EndReasons.PlannerAbort, null);

            coordinator.FixedUpdate();

            Assert.AreEqual(0, coordinator.PlanListWithProgress().Count);
            AssertRecorded(completed, aborted);
        }

        [TestMethod]
        public void ForgetsAll_OnASceneLoadRequest()
        {
            FlightSession session = new FlightSession(() => 0, readStockSceneReady: () => true);
            session.Hook(subscriptions, coordinator, planned);
            FakePlanVessel vessel = world.AddVessel("vessel", 1);
            Submit("a", 1, null);
            AssertRecorded(vessel);

            GameEvents.onGameSceneLoadRequested.Fire(GameScenes.SPACECENTER);

            Assert.IsFalse(planned.Contains(vessel.Id));
            Assert.AreEqual(0, planned.Snapshot().Count);
        }

        [TestMethod]
        public void IsCarriedToTheNextGeneration()
        {
            planned.Add(new FakePlanVessel { Id = uint.MaxValue });
            string carry = Json.Write(new Dictionary<string, object> { ["planned_vessels"] = planned.Snapshot() });
            PlannedVessels next = new PlannedVessels();

            next.Restore(Json.ParseObject(carry).Arr("planned_vessels"));

            Assert.IsTrue(next.Contains(uint.MaxValue));
            Assert.AreEqual(1, next.Snapshot().Count);
        }

        private int Submit(string probe, uint partId, uint? separatedFrom)
            => (int)coordinator.Submit(ProbeStepType.Plan(partId, separatedFrom, ProbeStepType.Step(probe)),
                replace: false)["id"];

        /// <summary>Each vessel is in the record and had its range written.</summary>
        private void AssertRecorded(params FakePlanVessel[] vessels)
        {
            foreach (FakePlanVessel vessel in vessels)
            {
                Assert.IsTrue(planned.Contains(vessel.Id), "not recorded: " + vessel.Name);
                Assert.IsTrue(ranges.Extended.Contains(vessel), "range not written: " + vessel.Name);
            }
        }

        private sealed class FakePlanRanges : IPlanRanges
        {
            public readonly List<IPlanVessel> Extended = new List<IPlanVessel>();

            public void Extend(IPlanVessel vessel) => Extended.Add(vessel);
        }
    }
}
