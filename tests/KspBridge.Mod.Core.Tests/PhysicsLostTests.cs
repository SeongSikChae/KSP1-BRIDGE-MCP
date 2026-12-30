using Microsoft.VisualStudio.TestTools.UnitTesting;
using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Core.Tests
{
    [TestClass]
    public sealed class PhysicsLostTests
    {
        private const double UnpackM = 800000;
        private const double NearM = 1000;
        private const double FarM = 900000;

        private static readonly RailsReading NoWarp = new RailsReading(false, 1, 4, activePacked: false);

        private readonly Subscriptions subscriptions = new Subscriptions(null);
        private FakePlanWorld world;
        private ProbeStepType probes;
        private EventLog events;
        private PlannedVessels planned;
        private Coordinator coordinator;
        private PhysicsLost lost;

        [TestInitialize]
        public void Init()
        {
            world = new FakePlanWorld();
            probes = new ProbeStepType();
            StepRegistry registry = new StepRegistry();
            registry.Add(probes);
            events = new EventLog(() => 0);
            planned = new PlannedVessels();
            coordinator = new Coordinator(registry, events, () => 0, world, () => null, () => 1, planned: planned);
            lost = new PhysicsLost(planned, events);
        }

        [TestCleanup]
        public void Release() => subscriptions.ReleaseAll();

        [TestMethod]
        public void OnRails_Unloaded_Removed_WithEveryField()
        {
            foreach (bool planEnded in new[] { false, true })
            {
                Init();
                FakePlanVessel vessel = PlanOn("upper", 1, planEnded);
                FakePlanVessel other = PlanOn("other", 10, planEnded);

                lost.Observe(Loaded(vessel, NearM), NoWarp);
                lost.Observe(OnRails(vessel, FarM), NoWarp);
                lost.Observe(Unloaded(vessel, FarM + 1), NoWarp);
                lost.Removed(Unloaded(vessel, FarM + 2));
                lost.Removed(OnRails(other, FarM));

                Dictionary<string, object>[] recorded = Recorded();
                CollectionAssert.AreEqual(new[] { "on_rails", "unloaded", "removed", "removed" },
                    recorded.Select(e => (string)Data(e)["change"]).ToArray());
                AssertEvent(recorded[0], vessel, FarM);
                AssertEvent(recorded[1], vessel, FarM + 1);
                AssertEvent(recorded[2], vessel, FarM + 2);
                AssertEvent(recorded[3], other, FarM);
            }
        }

        [TestMethod]
        public void UnknownDistance_IsNull()
        {
            FakePlanVessel vessel = PlanOn("upper", 1, ended: false);

            lost.Observe(Unloaded(vessel, null), NoWarp);

            Dictionary<string, object> data = Data(Recorded().Single());
            Assert.IsTrue(data.ContainsKey("distance_m"));
            Assert.IsNull(data["distance_m"]);
        }

        [TestMethod]
        public void LeavingAgain_IsRecordedAgain()
        {
            FakePlanVessel vessel = PlanOn("upper", 1, ended: false);

            lost.Observe(OnRails(vessel, FarM), NoWarp);
            lost.Observe(Loaded(vessel, NearM), NoWarp);
            lost.Observe(OnRails(vessel, FarM), NoWarp);

            CollectionAssert.AreEqual(new[] { "on_rails", "on_rails" },
                Recorded().Select(e => (string)Data(e)["change"]).ToArray());
        }

        [TestMethod]
        public void RailsWarp_Switch_AndCollision_AreNotRecorded()
        {
            RailsReading warping = new RailsReading(true, 1000, 4, activePacked: true);
            RailsReading switching = new RailsReading(false, 1, 4, activePacked: true);
            FakePlanVessel vessel = PlanOn("upper", 1, ended: false);

            lost.Observe(OnRails(vessel, FarM), warping);
            lost.Observe(OnRails(vessel, FarM), switching);
            lost.Observe(Loaded(vessel, NearM), NoWarp);
            lost.Removed(Loaded(vessel, FarM));

            Assert.AreEqual(0, Recorded().Length);

            FakePlanVessel left = PlanOn("left", 10, ended: false);

            lost.Observe(OnRails(left, FarM), NoWarp);
            lost.Observe(OnRails(left, FarM), warping);
            lost.Observe(OnRails(left, FarM), NoWarp);

            Assert.AreEqual("on_rails", Data(Recorded().Single())["change"]);
        }

        [TestMethod]
        public void UnrecordedVessels_AreNotRecorded()
        {
            FakePlanVessel vessel = world.AddVessel("without plan", 1);

            lost.Observe(OnRails(vessel, FarM), NoWarp);
            lost.Observe(Unloaded(vessel, FarM), NoWarp);
            lost.Removed(Unloaded(vessel, FarM));

            Assert.AreEqual(0, Recorded().Length);
        }

        [TestMethod]
        public void SceneLoad_EmptiesTheStates()
        {
            new GamePhysicsLost(planned, lost).Hook(subscriptions);
            FakePlanVessel vessel = PlanOn("upper", 1, ended: false);
            lost.Observe(Unloaded(vessel, FarM), NoWarp);

            GameEvents.onGameSceneLoadRequested.Fire(GameScenes.FLIGHT);
            lost.Observe(Unloaded(vessel, FarM), NoWarp);

            Assert.AreEqual(2, Recorded().Length);
        }

        private FakePlanVessel PlanOn(string name, uint partId, bool ended)
        {
            FakePlanVessel vessel = world.AddVessel(name, partId);
            probes[name].Done = ended;
            coordinator.Submit(ProbeStepType.Plan(partId, null, ProbeStepType.Step(name)), replace: false);
            coordinator.FixedUpdate();
            Assert.AreEqual(ended, coordinator.RunningPlanOn(vessel.Id) == null);
            return vessel;
        }

        private static VesselReading Loaded(FakePlanVessel vessel, double? distanceM)
            => new VesselReading(vessel.Id, vessel.Name, true, false, distanceM, UnpackM);

        private static VesselReading OnRails(FakePlanVessel vessel, double? distanceM)
            => new VesselReading(vessel.Id, vessel.Name, true, true, distanceM, UnpackM);

        private static VesselReading Unloaded(FakePlanVessel vessel, double? distanceM)
            => new VesselReading(vessel.Id, vessel.Name, false, true, distanceM, UnpackM);

        private Dictionary<string, object>[] Recorded()
            => events.Since(0, EventLog.Capacity).Where(e => (string)e["type"] == "physics_lost").ToArray();

        private static Dictionary<string, object> Data(Dictionary<string, object> evt)
            => (Dictionary<string, object>)evt["data"];

        private static void AssertEvent(Dictionary<string, object> evt, FakePlanVessel vessel, double distanceM)
        {
            Assert.IsFalse(evt.ContainsKey("plan_id"));
            Dictionary<string, object> data = Data(evt);
            CollectionAssert.AreEquivalent(new[] { "change", "vessel_id", "vessel", "distance_m" }, data.Keys.ToArray());
            Assert.AreEqual(vessel.Id, data["vessel_id"]);
            Assert.AreEqual(vessel.Name, data["vessel"]);
            Assert.AreEqual(distanceM, data["distance_m"]);
        }
    }
}
