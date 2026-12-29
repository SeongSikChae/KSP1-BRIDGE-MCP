using KspBridge.Mod.Core;
using KspBridge.Mod.Core.Tests;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Docking.Tests
{
    /// <summary>One step dock run by the real Coordinator against a game in memory.</summary>
    internal sealed class DockTestPlan
    {
        private readonly FakePlanWorld world = new FakePlanWorld();
        private double ut = 1000;

        public readonly FakeDockWorld World = new FakeDockWorld();

        public DockTestPlan()
        {
            StepRegistry registry = new StepRegistry();
            EventLog events = new EventLog(() => ut);
            registry.Add(new DockStepType(context => World));
            Coordinator = new Coordinator(registry, events, () => ut, world, () => null, () => 1, new GuardRegistry());
        }

        public Coordinator Coordinator { get; }

        /// <summary>The inputs that name the control port of the game in memory, as JSON members.</summary>
        public static string PortInputs => "\"part_id\":" + FakeDockWorld.PartId + ",\"module_index\":" + FakeDockWorld.ModuleIndex;

        /// <summary>What the step wrote on the last frame.</summary>
        public FlightCtrlState State { get; private set; }

        public bool IsRunning => Coordinator.Running;

        public void Submit(string more = "")
            => Coordinator.Submit(Json.ParseObject("{\"steps\":[{\"type\":\"dock\",\"params\":{" + PortInputs + more + "}}]}"),
                replace: false);

        /// <summary>One physics frame: the plan judges and writes the controls, then the game moves with them.</summary>
        public void Frame()
        {
            ut += FakeDockWorld.FrameS;
            Coordinator.FixedUpdate();
            Control();
            World.Advance(State);
        }

        /// <summary>Has the plan write the controls into a fresh state.</summary>
        public FlightCtrlState Control()
        {
            // The constructor without axes asks Unity for them.
            State = new FlightCtrlState(new float[0]);
            Coordinator.Control(world.Active, State);
            return State;
        }

        public Dictionary<string, object> Progress()
            => (Dictionary<string, object>)Coordinator.CurrentSummaryWithProgress()["step_progress"];
    }
}
