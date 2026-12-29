using KspBridge.Mod.Core;
using KspBridge.Mod.Core.Tests;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System;
using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Modules.Monitor.Tests
{
    /// <summary>The touchdown guard run by the real Coordinator: when a plan runs, and how the record sits among the plan's own events.</summary>
    [TestClass]
    public sealed class TouchdownPlanTests
    {
        private readonly FakePlanWorld world = new FakePlanWorld();
        private double ut;
        private string situation;
        private StubStepType step;
        private EventLog events;
        private GuardRegistry guards;
        private Coordinator coordinator;

        [TestInitialize]
        public void Init()
        {
            situation = "FLYING";
            StepRegistry registry = new StepRegistry();
            step = new StubStepType();
            registry.Add(step);
            events = new EventLog(() => ut);
            guards = new GuardRegistry();
            guards.Add(new TouchdownGuard(events, () => new TouchdownFrame(situation, "Kerbin", 1, 190, 5, -5)));
            coordinator = new Coordinator(registry, events, () => ut, world, () => null, () => 1, guards);
        }

        private static string Step(string extra = "") => "{\"type\":\"stub\"" + extra + "}";

        private Dictionary<string, object> Submit(params string[] steps)
            => coordinator.Submit(Json.ParseObject("{\"steps\":[" + string.Join(",", steps) + "]}"), replace: false);

        private void Frame(string frameSituation)
        {
            situation = frameSituation;
            ut += 0.02;
            coordinator.FixedUpdate();
        }

        private List<Dictionary<string, object>> Events() => events.Since(0, 1000);

        private List<Dictionary<string, object>> Touchdowns() => Events().Where(e => (string)e["type"] == "touchdown").ToList();

        private static bool IsEnd(Dictionary<string, object> e) => (string)e["type"] == "plan_completed" || (string)e["type"] == "plan_aborted";

        // ---- no plan runs

        [TestMethod]
        public void WithoutAPlan_NothingIsRecorded()
        {
            Frame("FLYING");
            Frame("LANDED");

            Assert.AreEqual(0, Events().Count);
        }

        [TestMethod]
        public void AfterThePlanEnded_NothingIsRecorded()
        {
            step.Finish = true;
            Submit(Step());
            Frame("FLYING");
            Assert.IsFalse(coordinator.Running);
            Frame("FLYING");
            Frame("LANDED");

            Assert.AreEqual(0, Touchdowns().Count);
        }

        [TestMethod]
        public void APlanSubmittedWhileGrounded_RecordsNothing_WhileItStaysGrounded()
        {
            situation = "LANDED";
            Submit(Step());
            Frame("LANDED");
            Frame("LANDED");

            Assert.IsTrue(coordinator.Running);
            Assert.AreEqual(0, Touchdowns().Count);
        }

        // ---- the plan ends on the touchdown frame

        [TestMethod]
        public void LastStepCompletes_OnTheTouchdownFrame_RecordsBeforePlanCompleted()
        {
            Submit(Step());
            Frame("FLYING");
            step.Finish = true;
            Frame("LANDED");

            AssertRecordedBeforeEnd("plan_completed");
        }

        [TestMethod]
        public void StepFails_OnTheTouchdownFrame_RecordsBeforePlanAborted()
        {
            Submit(Step());
            Frame("FLYING");
            step.FailMessage = "boom";
            Frame("LANDED");

            AssertRecordedBeforeEnd("plan_aborted");
        }

        [TestMethod]
        public void StepTimesOut_OnTheTouchdownFrame_RecordsBeforePlanAborted()
        {
            Submit(Step(",\"timeout_s\":1"));
            Frame("FLYING");
            ut += 2;
            Frame("LANDED");

            Assert.AreEqual(EndReasons.Timeout, coordinator.LastSummary["end_reason"]);
            AssertRecordedBeforeEnd("plan_aborted");
        }

        [TestMethod]
        [DataRow(-1)]
        [DataRow(1)]
        public void AnotherGuardTrips_OnTheTouchdownFrame_RecordsBeforePlanAborted(int otherPriority)
        {
            TripGuard other = new TripGuard(otherPriority);
            guards.Add(other);
            Submit(Step());
            Frame("FLYING");
            other.Trip = new GuardTrip(EndReasons.PartLoss, "lost");
            Frame("LANDED");

            Assert.AreEqual(EndReasons.PartLoss, coordinator.LastSummary["end_reason"]);
            AssertRecordedBeforeEnd("plan_aborted");
        }

        private void AssertRecordedBeforeEnd(string endType)
        {
            List<Dictionary<string, object>> all = Events();
            Dictionary<string, object> touchdown = all.Single(e => (string)e["type"] == "touchdown");
            Dictionary<string, object> end = all.Single(IsEnd);
            Assert.AreEqual(endType, (string)end["type"]);
            Assert.AreEqual(end["plan_id"], touchdown["plan_id"]);
            Assert.IsTrue(all.IndexOf(touchdown) < all.IndexOf(end));
            Assert.IsFalse(coordinator.Running);
        }

        // ---- the plan goes on

        [TestMethod]
        public void StepsThatDoNotEnd_KeepThePlanRunning_AfterTheTouchdown()
        {
            Dictionary<string, object> submitted = Submit(Step(), Step());
            Frame("FLYING");
            Frame("LANDED");
            Frame("LANDED");

            Assert.IsTrue(coordinator.Running);
            Assert.AreEqual(submitted["id"], coordinator.CurrentSummary["id"]);
            Assert.AreEqual("running", coordinator.CurrentSummary["state"]);
            Assert.IsFalse(Events().Any(IsEnd));
            Assert.AreEqual(1, Touchdowns().Count);
        }

        // ---- plan after plan

        [TestMethod]
        public void ANewPlan_AfterOneThatRecorded_RecordsItsOwnTouchdown()
        {
            Dictionary<string, object> first = Submit(Step());
            Frame("FLYING");
            step.Finish = true;
            Frame("LANDED");
            Assert.IsFalse(coordinator.Running);

            step.Finish = false;
            Dictionary<string, object> second = Submit(Step());
            Frame("FLYING");
            Frame("SPLASHED");

            List<Dictionary<string, object>> recorded = Touchdowns();
            Assert.AreEqual(2, recorded.Count);
            Assert.AreEqual(first["id"], recorded[0]["plan_id"]);
            Assert.AreEqual(second["id"], recorded[1]["plan_id"]);
            Assert.AreEqual("SPLASHED", ((Dictionary<string, object>)recorded[1]["data"])["situation"]);
        }

        private sealed class TripGuard : IPlanGuard
        {
            public TripGuard(int priority) => Priority = priority;

            public GuardTrip Trip;

            public IReadOnlyList<GuardOption> Options { get; } = new GuardOption[0];

            public int Priority { get; }

            public void Start(int planId)
            {
            }

            public GuardTrip Check(Func<string, bool> enabled) => Trip;

            public void Stop()
            {
            }
        }

        /// <summary>A step that runs until Finish is set, or fails once FailMessage is set.</summary>
        private sealed class StubStepType : IStepType
        {
            public bool Finish;
            public string FailMessage;

            public string Name => "stub";

            public string Describe() => "test step";

            public IStepRun Create(Dictionary<string, object> parameters) => new StubRun(this);
        }

        private sealed class StubRun : IStepRun
        {
            private readonly StubStepType type;

            public StubRun(StubStepType type) => this.type = type;

            public void Begin(StepContext context)
            {
            }

            public StepResult Judge(StepContext context)
            {
                if (type.FailMessage != null)
                    return StepResult.Failed(type.FailMessage);
                return type.Finish ? StepResult.Done : StepResult.Running;
            }

            public void Control(FlightCtrlState state, StepContext context)
            {
            }

            public void End(string reason)
            {
            }
        }
    }
}
