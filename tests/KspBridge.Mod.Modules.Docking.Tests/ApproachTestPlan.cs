using KspBridge.Mod.Core;
using KspBridge.Mod.Core.Tests;
using KspBridge.Mod.Modules.Control;
using KspBridge.Mod.Modules.Flight;
using System;
using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Modules.Docking.Tests
{
    /// <summary>One step approach run by the real Coordinator against a game in memory.</summary>
    internal sealed class ApproachTestPlan
    {
        private readonly FakePlanWorld world = new FakePlanWorld();
        private double ut = 1000;

        public readonly FakeApproachWorld World = new FakeApproachWorld();

        public ApproachTestPlan()
        {
            StepRegistry registry = new StepRegistry();
            Events = new EventLog(() => ut);
            registry.Add(new ApproachStepType(Events, context => World));
            registry.Add(new IdleStepType());
            Coordinator = new Coordinator(registry, Events, () => ut, world, () => null, () => 1, new GuardRegistry());
        }

        public EventLog Events { get; }

        public Coordinator Coordinator { get; }

        public double Ut => ut;

        /// <summary>Submits approach with the given inputs (JSON members), and a step that never ends after it.</summary>
        public void Submit(string inputs = "")
            => Coordinator.Submit(Json.ParseObject("{\"steps\":[{\"type\":\"approach\",\"params\":{" + inputs +
                "}},{\"type\":\"idle\"}]}"), replace: false);

        /// <summary>One physics frame: the plan judges, then the game moves with the throttle and the control command.</summary>
        public void Frame()
        {
            ut += FakeApproachWorld.FrameS;
            Coordinator.FixedUpdate();
            World.Advance(Command());
        }

        public List<Dictionary<string, object>> Recorded(string type)
            => Events.Since(0, 1000).Where(e => (string)e["type"] == type).ToList();

        public bool IsApproachOver
            => Recorded("approach_completed").Count > 0 || Recorded("plan_aborted").Count > 0;

        public Dictionary<string, object> Progress()
            => (Dictionary<string, object>)Coordinator.CurrentSummaryWithProgress()["step_progress"];

        /// <summary>The command the plan writes to the controls now (x pitch, y roll, z yaw).</summary>
        private Vec Command()
        {
            // The constructor without axes asks Unity for them.
            FlightCtrlState state = new FlightCtrlState(new float[0]);
            Coordinator.Control(world.Active, state);
            return new Vec(state.pitch, state.roll, state.yaw);
        }

        internal sealed class IdleStepType : IStepType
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
