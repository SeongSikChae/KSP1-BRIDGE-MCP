using Microsoft.VisualStudio.TestTools.UnitTesting;
using System;
using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Core.Tests
{
    /// <summary>Several plans on several vessels: waiting, starting, ending and querying them.</summary>
    [TestClass]
    public sealed class MultiPlanTests
    {
        private double ut;
        private FakePlanWorld world;
        private ProbeStepType probes;
        private EventLog events;
        private GuardRegistry guards;
        private Coordinator coordinator;

        [TestInitialize]
        public void Init()
        {
            ut = 100;
            world = new FakePlanWorld();
            probes = new ProbeStepType();
            StepRegistry registry = new StepRegistry();
            registry.Add(probes);
            events = new EventLog(() => ut);
            guards = new GuardRegistry();
            coordinator = new Coordinator(registry, events, () => ut, world, () => null, () => 1, guards);
        }

        private static string Step(string id, string extra = "") => ProbeStepType.Step(id, extra);

        private int Submit(string probe, uint? partId = null, uint? separatedFrom = null, bool replace = false)
            => (int)coordinator.Submit(ProbeStepType.Plan(partId, separatedFrom, Step(probe)), replace)["id"];

        private void Frame()
        {
            ut += 0.02;
            coordinator.FixedUpdate();
        }

        private void FrameAt(double at)
        {
            ut = at;
            coordinator.FixedUpdate();
        }

        private List<Dictionary<string, object>> OpenPlans()
            => coordinator.PlanListWithProgress().Cast<Dictionary<string, object>>().ToList();

        private Dictionary<string, object> Open(int planId) => OpenPlans().Single(p => (int)p["id"] == planId);

        private string State(int planId) => (string)Open(planId)["state"];

        private int[] OpenIds() => OpenPlans().Select(p => (int)p["id"]).ToArray();

        private Dictionary<string, object> EndData(int planId)
            => (Dictionary<string, object>)events.Since(0, 1000).Single(e => Equals(e["plan_id"], planId)
                && ((string)e["type"] == "plan_aborted" || (string)e["type"] == "plan_completed"))["data"];

        private string EndReason(int planId) => (string)EndData(planId)["end_reason"];

        private string EndDetail(int planId) => (string)EndData(planId)["detail"];

        private int Count(string type, int planId)
            => events.Since(0, 1000).Count(e => (string)e["type"] == type && Equals(e["plan_id"], planId));

        private static void AssertBadRequest(Action action, string contains = null)
        {
            BridgeException ex = Assert.ThrowsExactly<BridgeException>(action);
            Assert.AreEqual("bad_request", ex.Code);
            if (contains != null)
                StringAssert.Contains(ex.Message, contains);
        }

        [TestMethod]
        public void PartIdPlan_RunsOnTheVesselHoldingItsPart_WhenThePartStaysOnTheOldVessel()
        {
            FakePlanVessel old = world.AddVessel("old", 1, 2);
            old.Vessel = new Vessel();
            Submit("a", partId: 1);
            Frame();
            FakePlanVessel split = world.AddVessel("split", 2);
            split.Vessel = new Vessel();
            Frame();

            coordinator.Control(old, null);
            coordinator.Control(split, null);

            Probe probe = probes["a"];
            Assert.AreSame(old.Vessel, probe.BeginVessels.Single());
            Assert.AreEqual(1, probe.Controls);
            Assert.AreSame(old.Vessel, probe.ControlVessels.Single());
        }

        [TestMethod]
        public void WaitingPlan_NeitherStartsNorControls_UntilItsPartsAreApart()
        {
            world.MoveParts(world.Active, 1, 2, 3);
            int plan = Submit("a", partId: 1, separatedFrom: 2);
            Probe probe = probes["a"];

            void AssertStillWaiting(FakePlanVessel vessel)
            {
                Frame();
                coordinator.Control(vessel, null);
                Assert.AreEqual("waiting", State(plan));
                Assert.AreEqual(0, Count("step_started", plan));
                Assert.AreEqual(0, probe.Begins + probe.Judges + probe.Controls);
                Assert.AreEqual(0, coordinator.ControlledVessels.Count);
            }

            AssertStillWaiting(world.Active);
            world.AddVessel("other stage", 3);
            AssertStillWaiting(world.Active);
            FakePlanVessel together = world.AddVessel("together", 1, 2);
            AssertStillWaiting(together);

            world.AddVessel("apart", 1);
            Frame();

            Assert.AreEqual("running", State(plan));
        }

        [TestMethod]
        public void WaitingPlan_StartsWhenThePartStaysOnTheOldVessel()
        {
            world.MoveParts(world.Active, 1, 2);
            int plan = Submit("a", partId: 1, separatedFrom: 2);
            world.AddVessel("split", 2).Controllable = false;
            world.Active.Controllable = false;
            Frame();
            Frame();
            Assert.AreEqual("waiting", State(plan));

            world.Active.Controllable = true;
            Frame();

            Assert.AreEqual("running", State(plan));
            Assert.AreEqual(1, Count("step_started", plan));
        }

        [TestMethod]
        [DataRow(true)]
        [DataRow(false)]
        public void PartsAlreadyApart_StartWithoutWaitingForAnotherSplit(bool controllable)
        {
            world.MoveParts(world.Active, 1);
            world.AddVessel("other", 2);
            world.Active.Controllable = controllable;

            Dictionary<string, object> answer = coordinator.Submit(ProbeStepType.Plan(1, 2, Step("a")), replace: false);
            int plan = (int)answer["id"];

            Assert.AreEqual(controllable ? "pending" : "waiting", answer["state"]);
            Frame();
            Assert.AreEqual(controllable ? 1 : 0, Count("step_started", plan));
            world.Active.Controllable = true;
            Frame();
            Assert.AreEqual(1, Count("step_started", plan));
        }

        [TestMethod]
        public void DestroyedTargetOrReferencePart_FailsTheStart()
        {
            int Waiting()
            {
                Init();
                world.MoveParts(world.Active, 1, 2);
                return Submit("a", partId: 1, separatedFrom: 2);
            }

            void AssertStartFailed(int plan, uint part, string vessel)
            {
                Frame();
                Assert.AreEqual(EndReasons.StartFailed, EndReason(plan));
                StringAssert.Contains(EndDetail(plan), "part " + part);
                Assert.AreEqual(0, Count("step_started", plan));
                Assert.AreEqual(vessel, coordinator.LastSummary["vessel"]);
            }

            int id = Waiting();
            world.DestroyPart(1);
            AssertStartFailed(id, 1, "active");

            id = Waiting();
            world.AddVessel("booster", 1).Controllable = false;
            Frame();
            world.DestroyPart(1);
            AssertStartFailed(id, 1, "booster");

            id = Waiting();
            world.DestroyPart(2);
            AssertStartFailed(id, 2, "active");

            id = Waiting();
            FakePlanVessel booster = world.AddVessel("booster", 1);
            booster.Controllable = false;
            Frame();
            world.DestroyPart(2);
            booster.Controllable = true;
            Frame();
            Assert.AreEqual("running", State(id));
        }

        [TestMethod]
        public void StartOnAVesselWithARunningPlan_FailsTheStart()
        {
            world.MoveParts(world.Active, 1, 2);
            int running = Submit("a");
            int waiting = Submit("b", partId: 1, separatedFrom: 2);
            world.AddVessel("split", 2);
            world.Active.Controllable = false;
            Frame();
            Assert.AreEqual("waiting", State(waiting));

            world.Active.Controllable = true;
            Frame();

            Assert.AreEqual(EndReasons.StartFailed, EndReason(waiting));
            StringAssert.Contains(EndDetail(waiting), "plan " + running);
            Assert.AreEqual("running", State(running));
        }

        [TestMethod]
        public void ImmediateSubmitOnABusyVessel_WithoutReplace_NamesTheRunningPlan()
        {
            world.MoveParts(world.Active, 1);
            world.AddVessel("second", 10);
            world.AddVessel("third", 30);
            int first = Submit("a");
            int second = Submit("b", partId: 10);
            Frame();

            AssertBadRequest(() => Submit("c", partId: 10), "plan " + second + " ");
            AssertBadRequest(() => Submit("c", partId: 10, separatedFrom: 1), "plan " + second + " ");
            AssertBadRequest(() => Submit("c"), "plan " + first + " ");

            CollectionAssert.AreEqual(new[] { first, second }, OpenIds());
            Assert.AreEqual("running", State(first));
            Assert.AreEqual("running", State(second));
            int accepted = Submit("d", partId: 30);
            Assert.AreEqual("pending", State(accepted));
        }

        [TestMethod]
        public void Replace_EndsOnlyTheRunningPlanOfThatVessel()
        {
            world.AddVessel("second", 10, 11);
            int first = Submit("a");
            int second = Submit("b", partId: 10);
            int waiting = Submit("c", partId: 11, separatedFrom: 10);
            Frame();

            int replacement = Submit("d", partId: 10, replace: true);
            Frame();

            Assert.AreEqual(EndReasons.PlannerAbort, EndReason(second));
            CollectionAssert.AreEqual(new[] { first, waiting, replacement }, OpenIds());
            Assert.AreEqual("running", State(first));
            Assert.AreEqual("waiting", State(waiting));
            Assert.AreEqual("running", State(replacement));
        }

        [TestMethod]
        [DataRow(EndReasons.Completed)]
        [DataRow(EndReasons.StepFailed)]
        [DataRow(EndReasons.Timeout)]
        [DataRow(EndReasons.PartLoss)]
        public void OnePlanEnding_LeavesTheOtherVesselsPlanRunning(string reason)
        {
            FactoryGuard first = null;
            guards.Add(new GuardOption[0], 0, plan =>
            {
                FactoryGuard guard = new FactoryGuard(plan);
                if (plan.PlanId == 1)
                    first = guard;
                return guard;
            });
            world.AddVessel("second", 10, 11);
            int one = (int)coordinator.Submit(ProbeStepType.Plan(null, null,
                Step("a", reason == EndReasons.Timeout ? ",\"timeout_s\":0.01" : "")), replace: false)["id"];
            int two = Submit("b", partId: 10);
            int waiting = Submit("c", partId: 11, separatedFrom: 10);
            Frame();

            if (reason == EndReasons.Completed)
                probes["a"].Done = true;
            else if (reason == EndReasons.StepFailed)
                probes["a"].Fail = true;
            else if (reason == EndReasons.PartLoss)
                first.Trip = new GuardTrip(EndReasons.PartLoss, "x");
            Frame();

            Assert.AreEqual(reason, EndReason(one));
            Assert.AreEqual("running", State(two));
            Assert.AreEqual("waiting", State(waiting));
            probes["b"].Done = true;
            Frame();
            Assert.AreEqual(EndReasons.Completed, EndReason(two));
            Assert.AreEqual("waiting", State(waiting));
        }

        [TestMethod]
        public void Control_ReachesOnlyThePlanOfThatVessel()
        {
            world.Active.Vessel = new Vessel();
            FakePlanVessel other = world.AddVessel("other", 10);
            other.Vessel = new Vessel();
            RecordingHold activeHold = new RecordingHold();
            RecordingHold otherHold = new RecordingHold();
            probes["active"].OnBegin = c => c.Plan.SetHold(activeHold, "x");
            probes["other"].OnBegin = c => c.Plan.SetHold(otherHold, "x");

            Submit("other", partId: 10);
            Frame();
            coordinator.Control(world.Active, null);
            Assert.AreEqual(0, otherHold.Vessels.Count, "the active vessel gets nothing from another vessel's plan");
            Assert.AreEqual(0, probes["other"].Controls);

            Submit("active");
            Frame();
            coordinator.Control(other, null);

            Assert.AreSame(other.Vessel, otherHold.Vessels.Single());
            Assert.AreEqual(1, probes["other"].Controls);
            Assert.AreSame(other.Vessel, probes["other"].ControlVessels.Single());
            Assert.AreEqual(0, activeHold.Vessels.Count);
            Assert.AreEqual(0, probes["active"].Controls);

            coordinator.Control(world.Active, null);

            Assert.AreSame(world.Active.Vessel, activeHold.Vessels.Single());
            Assert.AreSame(world.Active.Vessel, probes["active"].ControlVessels.Single());
            Assert.AreEqual(1, otherHold.Vessels.Count);
        }

        [TestMethod]
        public void TwoVesselPlans_ProgressInTheSameFrames()
        {
            world.AddVessel("second", 10);
            int longPlan = Submit("long");
            int shortPlan = (int)coordinator.Submit(ProbeStepType.Plan(10, null, Step("first"), Step("next")), replace: false)["id"];
            probes["first"].Done = true;

            Frame();
            Frame();

            double[] started = events.Since(0, 1000).Where(e => (string)e["type"] == "step_started")
                .Select(e => (double)e["ut"]).ToArray();
            Assert.AreEqual(started[0], started[1]);
            Assert.AreEqual(1, probes["next"].Begins);
            Assert.AreEqual(1, Count("step_started", longPlan));
            Assert.AreEqual(2, Count("step_started", shortPlan));
            Assert.AreEqual(0, Count("step_completed", longPlan));
        }

        [TestMethod]
        public void OnlyWaitingPlans_AreNotRunning()
        {
            world.MoveParts(world.Active, 1, 2);
            Submit("a", partId: 1, separatedFrom: 2);
            Frame();

            Assert.IsFalse(coordinator.Running);
            Assert.AreEqual(0, coordinator.ControlledVessels.Count);
        }

        [TestMethod]
        public void WaitingSubmit_WhileTranslating_IsBadRequest()
        {
            TranslationStatus translation = new TranslationStatus();
            translation.Provide(at => true);
            StepRegistry registry = new StepRegistry();
            registry.Add(probes);
            coordinator = new Coordinator(registry, events, () => ut, world, () => null, () => 1, guards, translation);
            world.MoveParts(world.Active, 1, 2);

            AssertBadRequest(() => Submit("a", partId: 1, separatedFrom: 2));

            Assert.AreEqual(0, OpenPlans().Count);
        }

        [TestMethod]
        public void FactoryGuard_IsMadePerRunningPlan_AndStoppedWithIt()
        {
            List<FactoryGuard> made = new List<FactoryGuard>();
            guards.Add(new GuardOption[0], 0, plan =>
            {
                made.Add(new FactoryGuard(plan));
                return made[made.Count - 1];
            });
            world.MoveParts(world.Active, 1, 2);
            int waiting = Submit("a", partId: 1, separatedFrom: 2);
            Frame();
            Assert.AreEqual(0, made.Count);

            world.AddVessel("second", 10);
            int running = Submit("b", partId: 10);
            world.AddVessel("split", 2);
            Frame();

            CollectionAssert.AreEqual(new[] { running, waiting }, made.Select(g => g.StartedFor).ToArray());
            coordinator.AbortPlan(running, EndReasons.PlannerAbort, null);
            CollectionAssert.AreEqual(new[] { 1, 0 }, made.Select(g => g.Stops).ToArray());
            coordinator.AbortPlan(waiting, EndReasons.PlannerAbort, null);
            CollectionAssert.AreEqual(new[] { 1, 1 }, made.Select(g => g.Stops).ToArray());
        }

        [TestMethod]
        public void OutOfRange_EndsOnlyThePlansOfThatVessel()
        {
            FakePlanVessel far = world.AddVessel("far", 10, 11);
            int near = Submit("a");
            int running = Submit("b", partId: 10);
            int waiting = Submit("c", partId: 11, separatedFrom: 10);
            Frame();

            far.OutOfRangeDistanceM = 400;
            Frame();

            Assert.AreEqual(EndReasons.OutOfRange, EndReason(running));
            Assert.AreEqual(EndReasons.OutOfRange, EndReason(waiting));
            StringAssert.Contains(EndDetail(running), "400 m");
            StringAssert.Contains(EndDetail(waiting), "400 m");
            CollectionAssert.AreEqual(new[] { near }, OpenIds());
            Assert.AreEqual("running", State(near));
        }

        [TestMethod]
        [DataRow(true)]
        [DataRow(false)]
        public void ReloadAbort_EndsWaitingPlans(bool withARunningPlan)
        {
            world.MoveParts(world.Active, 1, 2);
            if (withARunningPlan)
                Submit("running");
            Submit("a", partId: 1, separatedFrom: 2);
            int[] open = OpenIds();

            coordinator.Abort(EndReasons.Reload, "x");

            foreach (int plan in open)
                Assert.AreEqual(EndReasons.Reload, EndReason(plan));
            Assert.AreEqual(0, OpenPlans().Count);
        }

        [TestMethod]
        public void Running_IsTrueForAnyRunningPlan_FalseForWaitingOnly()
        {
            Assert.IsFalse(coordinator.Running);

            world.MoveParts(world.Active, 1, 2);
            int waiting = Submit("a", partId: 1, separatedFrom: 2);
            Assert.IsFalse(coordinator.Running);

            coordinator.AbortPlan(waiting, EndReasons.PlannerAbort, null);
            world.AddVessel("second", 10);
            Submit("b", partId: 10);
            Assert.IsTrue(coordinator.Running);
        }

        [TestMethod]
        [DataRow(true)]
        [DataRow(false)]
        public void AbortWithoutId_EndsEveryPlan_AndNoPlanIsBadRequest(bool activeHasAPlan)
        {
            world.AddVessel("second", 10, 11);
            int other = Submit("a", partId: 10);
            int active = activeHasAPlan ? Submit("b") : 0;
            int waiting = Submit("c", partId: 11, separatedFrom: 10);
            Frame();
            int[] all = OpenIds();

            Dictionary<string, object> answer = CoreModule.PlanAbort(coordinator, new Dictionary<string, object>());

            foreach (int plan in all)
                Assert.AreEqual(EndReasons.PlannerAbort, EndReason(plan));
            CollectionAssert.AreEqual(all, ((List<object>)answer["plans"]).Select(p => (int)((Dictionary<string, object>)p)["id"]).ToArray());
            Assert.AreEqual(activeHasAPlan ? active : other, answer["id"]);
            Assert.AreEqual(waiting, coordinator.LastSummary["id"]);
            Assert.IsFalse(coordinator.LastSummary.ContainsKey("plans"));
            AssertBadRequest(() => CoreModule.PlanAbort(coordinator, new Dictionary<string, object>()));
        }

        [TestMethod]
        public void AbortById_EndsOnlyThatPlan_BadIdsChangeNothing()
        {
            world.AddVessel("second", 10, 11);
            int ended = Submit("a");
            coordinator.AbortPlan(ended, EndReasons.PlannerAbort, null);
            int first = Submit("b");
            int second = Submit("c", partId: 10);
            int waiting = Submit("d", partId: 11, separatedFrom: 10);
            Dictionary<string, object> PlanAbort(string value)
                => CoreModule.PlanAbort(coordinator, Json.ParseObject("{\"plan_id\":" + value + "}"));

            foreach (string value in new[] { "99", ended.ToString(), "0", "-1", "1.5", "\"1\"", "true", "[]", "4294967296" })
                AssertBadRequest(() => PlanAbort(value));
            CollectionAssert.AreEqual(new[] { first, second, waiting }, OpenIds());

            foreach (int plan in new[] { second, waiting })
            {
                Dictionary<string, object> answer = PlanAbort(plan.ToString());

                Assert.AreEqual(plan, answer["id"]);
                Assert.AreEqual(plan, ((Dictionary<string, object>)((List<object>)answer["plans"]).Single())["id"]);
                Assert.AreEqual(EndReasons.PlannerAbort, EndReason(plan));
            }
            CollectionAssert.AreEqual(new[] { first }, OpenIds());
        }

        [TestMethod]
        public void PlanGet_ListsEveryOpenPlan_CurrentIsTheActiveVessels()
        {
            world.AddVessel("second", 10, 11);
            int other = Submit("a", partId: 10);
            int active = Submit("b");
            int waiting = Submit("c", partId: 11, separatedFrom: 10);
            Frame();

            Dictionary<string, object> answer = CoreModule.PlanGet(coordinator);

            List<Dictionary<string, object>> plans = ((List<object>)answer["plans"]).Cast<Dictionary<string, object>>().ToList();
            CollectionAssert.AreEqual(new[] { other, active, waiting }, plans.Select(p => (int)p["id"]).ToArray());
            foreach (string key in new[] { "step_progress", "hold", "step_elapsed_s", "step_timeout_remaining_s" })
                Assert.IsNull(plans[2][key], key);
            Assert.AreEqual(active, ((Dictionary<string, object>)answer["current"])["id"]);

            coordinator.AbortPlan(active, EndReasons.PlannerAbort, null);
            answer = CoreModule.PlanGet(coordinator);

            Assert.IsNull(answer["current"]);
            CollectionAssert.AreEqual(new[] { other, waiting }, OpenIds());
            Assert.AreEqual(2, ((List<object>)answer["plans"]).Count);
        }

        [TestMethod]
        public void PlanGet_LastIsTheLatestEnded_AndOnePlanKeepsItsFields()
        {
            object LastId() => ((Dictionary<string, object>)CoreModule.PlanGet(coordinator)["last"])["id"];

            world.AddVessel("second", 10);
            int first = Submit("a");
            int second = Submit("b", partId: 10);
            coordinator.AbortPlan(second, EndReasons.PlannerAbort, null);
            Frame();
            coordinator.AbortPlan(first, EndReasons.PlannerAbort, null);
            Assert.AreEqual(first, LastId(), "the later one");

            Init();
            world.AddVessel("second", 10);
            Submit("a");
            second = Submit("b", partId: 10);
            coordinator.Abort(EndReasons.PlannerAbort, null);
            Assert.AreEqual(second, LastId(), "ended together");

            ut = 10;   // a loaded save
            int afterLoad = Submit("c");
            coordinator.Abort(EndReasons.PlannerAbort, null);
            Assert.AreEqual(afterLoad, LastId());

            Init();
            world.MoveParts(world.Active, 1, 2);
            int running = Submit("a");
            int waiting = Submit("b", partId: 1, separatedFrom: 2);
            Frame();
            probes["a"].Done = true;
            world.DestroyPart(1);
            Frame();
            Assert.AreEqual(EndReasons.Completed, EndReason(running));
            Assert.AreEqual(waiting, LastId(), "same frame: the larger id");

            Init();
            AssertOnePlanKeepsItsFields();
        }

        private void AssertOnePlanKeepsItsFields()
        {
            string[] ended =
            {
                "id", "state", "step_index", "step_type", "step_count", "end_reason", "end_detail", "submitted_ut", "ended_ut",
                "abort_on", "steps", "part_id", "start", "vessel", "vessel_id",
            };
            string[] running = ended.Concat(new[]
            {
                "elapsed_s", "step_elapsed_s", "step_timeout_remaining_s", "step_progress", "step_progress_error", "hold",
                "hold_error",
            }).ToArray();
            guards.Add(new[] { new GuardOption("kept_on", true), new GuardOption("kept_off", false) }, 0, p => new FactoryGuard(p));
            int plan = (int)coordinator.Submit(ProbeStepType.Plan(null, null, Step("a", ",\"timeout_s\":20")), replace: false)["id"];
            Frame();
            double begunUt = ut;
            Frame();

            Dictionary<string, object> current = (Dictionary<string, object>)CoreModule.PlanGet(coordinator)["current"];

            CollectionAssert.AreEquivalent(running, current.Keys.ToArray());
            Assert.AreEqual(plan, current["id"]);
            Assert.AreEqual("running", current["state"]);
            Assert.AreEqual(0, current["step_index"]);
            Assert.AreEqual("probe", current["step_type"]);
            Assert.AreEqual(1, current["step_count"]);
            Assert.AreEqual(100.0, current["submitted_ut"]);
            Assert.IsNull(current["end_reason"]);
            Assert.AreEqual(ut - 100, (double)current["elapsed_s"], 1e-9);
            Assert.AreEqual(0.02, (double)current["step_elapsed_s"], 1e-9);
            Assert.AreEqual(19.98, (double)current["step_timeout_remaining_s"], 1e-9);
            foreach (string key in new[] { "end_detail", "ended_ut", "step_progress", "step_progress_error", "hold", "hold_error" })
                Assert.IsNull(current[key], key);
            Dictionary<string, object> abortOn = (Dictionary<string, object>)current["abort_on"];
            CollectionAssert.AreEquivalent(new[] { "kept_on", "kept_off" }, abortOn.Keys.ToArray());
            Assert.AreEqual(true, abortOn["kept_on"]);
            Assert.AreEqual(false, abortOn["kept_off"]);
            Dictionary<string, object> step = (Dictionary<string, object>)((List<object>)current["steps"]).Single();
            CollectionAssert.AreEquivalent(
                new[] { "index", "type", "params", "timeout_s", "state", "start_ut", "end_ut", "message" }, step.Keys.ToArray());
            Assert.AreEqual(0, step["index"]);
            Assert.AreEqual("probe", step["type"]);
            Assert.AreEqual("a", ((Dictionary<string, object>)step["params"])["id"]);
            Assert.AreEqual(20.0, step["timeout_s"]);
            Assert.AreEqual("running", step["state"]);
            Assert.AreEqual(begunUt, step["start_ut"]);
            Assert.IsNull(step["end_ut"]);
            Assert.IsNull(step["message"]);

            coordinator.Abort(EndReasons.PlannerAbort, "stop");
            Dictionary<string, object> last = (Dictionary<string, object>)CoreModule.PlanGet(coordinator)["last"];

            CollectionAssert.AreEquivalent(ended, last.Keys.ToArray());
            Assert.AreEqual("aborted", last["state"]);
            Assert.AreEqual("stop", last["end_detail"]);
            Assert.AreEqual(ut, last["ended_ut"]);
        }

        [TestMethod]
        public void Summary_FollowsThePlanVessel_AndEchoesItsTarget()
        {
            FakePlanVessel stack = world.AddVessel("stack", 1, 2);
            int targeted = Submit("a", partId: 1, separatedFrom: 2);
            int untargeted = Submit("b");

            void AssertVessel(Dictionary<string, object> summary, FakePlanVessel vessel)
            {
                Assert.AreEqual(vessel.Name, summary["vessel"]);
                Assert.AreEqual(vessel.Id, summary["vessel_id"]);
                Assert.AreEqual(1u, summary["part_id"]);
                Assert.AreEqual(2u, ((Dictionary<string, object>)summary["start"])["separated_from"]);
            }

            AssertVessel(Open(targeted), stack);
            Assert.IsNull(Open(untargeted)["part_id"]);
            Assert.IsNull(Open(untargeted)["start"]);
            Assert.AreEqual(world.Active.Name, Open(untargeted)["vessel"]);

            FakePlanVessel booster = world.AddVessel("booster", 1);
            Frame();
            AssertVessel(Open(targeted), booster);

            FakePlanVessel third = world.AddVessel("third", 1);
            AssertVessel(coordinator.AbortPlan(targeted, EndReasons.PlannerAbort, null), third);

            int destroyed = Submit("c", partId: 1, separatedFrom: 2);
            world.DestroyPart(1);
            AssertVessel(coordinator.AbortPlan(destroyed, EndReasons.PlannerAbort, null), third);
        }

        [TestMethod]
        public void StatusSummary_IsTheActiveVesselsPlan_ElseTheLastOfThisSession()
        {
            world.AddVessel("second", 10);
            int other = Submit("a", partId: 10);
            Assert.IsNull(coordinator.StatusSummary(1), "another vessel's plan, nothing ended");

            int active = Submit("b");
            Assert.AreEqual(active, coordinator.StatusSummary(1)["id"]);

            coordinator.AbortPlan(active, EndReasons.PlannerAbort, null);
            Assert.AreEqual(active, coordinator.StatusSummary(1)["id"], "the ended one while another vessel's plan runs");
            CollectionAssert.AreEqual(new[] { other }, OpenIds());

            Assert.IsNull(coordinator.StatusSummary(2), "it ran in an earlier flight session");
        }

        [TestMethod]
        [DataRow(true)]
        [DataRow(false)]
        public void NextStep_WaitsForTheNewVesselToBeControllable(bool becomesControllable)
        {
            world.MoveParts(world.Active, 1, 2);
            FakePlanVessel split = null;
            probes["split"].Done = true;
            probes["split"].OnBegin = c =>
            {
                split = world.AddVessel("split", 2);
                split.Controllable = false;
            };
            ut = 99.9;
            int plan = (int)coordinator.Submit(ProbeStepType.Plan(2, null, Step("split"), Step("next")), replace: false)["id"];
            FrameAt(99.98);
            FrameAt(100);   // the first frame that sees the split

            FrameAt(100.98);

            Assert.AreEqual(0, probes["next"].Begins);
            Assert.AreEqual(0, Count("step_failed", plan));
            Assert.AreEqual("running", State(plan));

            if (becomesControllable)
            {
                split.Controllable = true;
                FrameAt(100.99);
            }
            else
            {
                FrameAt(101);
            }

            Assert.AreEqual(1, probes["next"].Begins);
        }

        [TestMethod]
        public void SwitchingTheActiveVessel_KeepsTheRunningStepAndHold()
        {
            FakePlanVessel own = world.Active;
            FakePlanVessel other = world.AddVessel("other", 10);
            RecordingHold hold = new RecordingHold();
            probes["hold"].OnBegin = c => c.Plan.SetHold(hold, "x");
            probes["hold"].Done = true;
            int plan = (int)coordinator.Submit(ProbeStepType.Plan(null, null, Step("hold"), Step("stay")), replace: false)["id"];
            Frame();
            Frame();
            double elapsed = (double)Open(plan)["step_elapsed_s"];

            foreach (FakePlanVessel active in new[] { other, own })
            {
                world.Active = active;
                int held = hold.Vessels.Count;
                Frame();
                coordinator.Control(own, null);

                Assert.AreEqual(held + 1, hold.Vessels.Count, active.Name);
                double now = (double)Open(plan)["step_elapsed_s"];
                Assert.IsTrue(now > elapsed, active.Name + ": " + now + " after " + elapsed);
                elapsed = now;
            }

            Assert.AreEqual(1, probes["stay"].Begins);
            Assert.AreEqual("running", State(plan));
        }

        private sealed class RecordingHold : IPlanHold
        {
            public readonly List<Vessel> Vessels = new List<Vessel>();

            public void Control(FlightCtrlState state, Vessel vessel) => Vessels.Add(vessel);

            public Dictionary<string, object> Describe() => new Dictionary<string, object>();
        }

        private sealed class FactoryGuard : IPlanGuard
        {
            private readonly IGuardedPlan plan;

            public FactoryGuard(IGuardedPlan plan) => this.plan = plan;

            public GuardTrip Trip;
            public int StartedFor;
            public int Stops;

            public IReadOnlyList<GuardOption> Options => new GuardOption[0];

            public int Priority => 0;

            public void Start(int planId) => StartedFor = planId == plan.PlanId ? planId : -1;

            public GuardTrip Check(Func<string, bool> enabled) => Trip;

            public void Stop() => Stops++;
        }
    }
}
