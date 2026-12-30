using Microsoft.VisualStudio.TestTools.UnitTesting;
using System;
using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Core.Tests
{
    /// <summary>Steps that work only on the active vessel, in plans on the active vessel and on another one.</summary>
    [TestClass]
    public sealed class ActiveVesselStepTests
    {
        private const string Refusal = "the plan's vessel is not the active vessel";

        private double ut;
        private FakePlanWorld world;
        private EventLog events;
        private Coordinator coordinator;
        private CountingRun pass;
        private ActiveOnlyRun only;

        [TestInitialize]
        public void Init()
        {
            ut = 100;
            world = new FakePlanWorld();
            pass = new CountingRun { Done = true };
            only = new ActiveOnlyRun();
            StepRegistry registry = new StepRegistry();
            registry.Add(new OneRunStepType("pass", pass));
            registry.Add(new OneRunStepType("only", only));
            registry.Add(new OneRunStepType("stay", new CountingRun()));
            events = new EventLog(() => ut);
            coordinator = new Coordinator(registry, events, () => ut, world, () => null, () => 1);
        }

        private Dictionary<string, object> Submit(uint? partId, params string[] types)
            => coordinator.Submit(Json.ParseObject("{\"steps\":["
                + string.Join(",", types.Select(t => "{\"type\":\"" + t + "\"}")) + "]"
                + (partId.HasValue ? ",\"part_id\":" + partId : "") + "}"), replace: false);

        private void Frame()
        {
            ut += 0.02;
            coordinator.FixedUpdate();
        }

        private Dictionary<string, object> EndData()
            => (Dictionary<string, object>)events.Since(0, 1000)
                .Single(e => (string)e["type"] == "plan_aborted" || (string)e["type"] == "plan_completed")["data"];

        [TestMethod]
        public void ActiveOnlyStep_OnAnotherVessel_FailsWithoutBeginOrEnd()
        {
            FakePlanVessel active = world.Active;
            FakePlanVessel other = world.AddVessel("other", 10);
            Dictionary<string, object> answer = Submit(10, "pass", "only");
            Assert.AreEqual("pending", answer["state"]);

            Frame();
            Frame();
            coordinator.Control(other, new FlightCtrlState(new float[0]));

            List<Dictionary<string, object>> recorded = events.Since(0, 1000);
            int started = recorded.FindIndex(e => (string)e["type"] == "step_started"
                && Equals(((Dictionary<string, object>)e["data"])["index"], 1));
            int aborted = recorded.FindIndex(e => (string)e["type"] == "plan_aborted");
            Assert.IsTrue(started >= 0 && aborted > started, "step_started of step 1, then plan_aborted");
            Assert.AreEqual(EndReasons.StepFailed, EndData()["end_reason"]);
            Assert.AreEqual("step 1 (only): " + Refusal, EndData()["detail"]);
            Assert.AreEqual(0, only.Begins);
            Assert.AreEqual(0, only.Judges);
            Assert.AreEqual(0, only.Controls);
            Assert.AreEqual(0, only.Ends);
            Assert.AreSame(active, world.Active);
        }

        [TestMethod]
        public void ActiveOnlyStep_WhenASplitMovesThePlanOffTheActiveVessel_FailsAndEnds()
        {
            FakePlanVessel active = world.Active;
            world.MoveParts(active, 1, 2);
            Submit(2, "only");
            Frame();
            Assert.AreEqual(1, only.Begins);
            int judges = only.Judges;

            world.AddVessel("split", 2);
            Frame();

            Assert.AreEqual(judges, only.Judges);
            Assert.AreEqual(EndReasons.StepFailed, EndData()["end_reason"]);
            StringAssert.Contains((string)EndData()["detail"], "not the active vessel");
            Assert.AreEqual(1, only.Ends);
            Assert.AreSame(active, world.Active);
        }

        [TestMethod]
        public void ActiveOnlyStep_FailsWhenTheActiveVesselChanges()
        {
            Subscriptions subscriptions = new Subscriptions(null);
            GameScenes sceneBeforeTest = HighLogic.LoadedScene;
            HighLogic.LoadedScene = GameScenes.FLIGHT;
            try
            {
                new FlightSession(resumeControlState: _ => { }).Hook(subscriptions, coordinator);
                Submit(null, "only");
                Frame();
                Assert.AreEqual(1, only.Begins);

                world.Active = world.AddVessel("other");
                GameEvents.onVesselChange.Fire(new Vessel { persistentId = world.Active.Id });
                Frame();
            }
            finally
            {
                subscriptions.ReleaseAll();
                HighLogic.LoadedScene = sceneBeforeTest;
            }

            Assert.AreEqual(EndReasons.StepFailed, EndData()["end_reason"]);
            StringAssert.Contains((string)EndData()["detail"], "not the active vessel");
            Assert.AreEqual(1, only.Ends);
        }

        [TestMethod]
        public void ActiveOnlyStep_OnTheActiveVessel_Runs()
        {
            Submit(null, "only");

            Frame();

            Assert.AreEqual(1, only.Begins);
            Assert.AreEqual("running", coordinator.CurrentSummary["state"]);
        }

        [TestMethod]
        public void StepThatDoesNotRequireTheActiveVessel_RunsOnAnotherVessel()
        {
            world.AddVessel("other", 10);
            Submit(10, "pass");

            for (int i = 0; i < 100 && coordinator.Running; i++)
                Frame();

            Assert.AreEqual(1, pass.Begins);
            Assert.AreEqual(EndReasons.Completed, EndData()["end_reason"]);
        }

        [TestMethod]
        public void PlanScope_AfterTheEnd_DoesNotThrow()
        {
            world.AddVessel("other", 10);
            bool? otherRunning = null;
            pass.OnBegin = context => context.Plan.AtEnd("read", _ =>
            {
                Vessel vessel = context.Plan.Vessel;
                otherRunning = context.Plan.OtherVesselPlanRunning;
            });
            Submit(10, "stay");
            Submit(null, "pass");

            Frame();

            Assert.IsTrue(coordinator.Running, "the other vessel's plan goes on");
            Assert.AreEqual(false, otherRunning, "read at the end of the plan");
            Assert.IsFalse(events.Since(0, 1000).Any(e => (string)e["type"] == "plan_end_error"));
        }

        private class CountingRun : IStepRun
        {
            public int Begins;
            public int Judges;
            public int Controls;
            public int Ends;
            public bool Done;
            public Action<StepContext> OnBegin;

            public void Begin(StepContext context)
            {
                Begins++;
                OnBegin?.Invoke(context);
            }

            public StepResult Judge(StepContext context)
            {
                Judges++;
                return Done ? StepResult.Done : StepResult.Running;
            }

            public void Control(FlightCtrlState state, StepContext context) => Controls++;

            public void End(string reason) => Ends++;
        }

        private sealed class ActiveOnlyRun : CountingRun, IActiveVesselStep
        {
            public bool RequiresActiveVessel => true;
        }

        private sealed class OneRunStepType : IStepType
        {
            private readonly IStepRun run;

            public OneRunStepType(string name, IStepRun run)
            {
                Name = name;
                this.run = run;
            }

            public string Name { get; }

            public string Describe() => "test step";

            public IStepRun Create(Dictionary<string, object> parameters) => run;
        }
    }
}
