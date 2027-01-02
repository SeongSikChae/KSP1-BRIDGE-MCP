using KspBridge.Mod.Core;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Control
{
    /// <summary>
    /// Step "throttle": sets the game's throttle as if the player had, so it stays in the later steps and after the plan completes
    /// (D001). When the plan ends otherwise, the throttle goes to 0 (ThrottleControl, ThrottleRule).
    /// </summary>
    internal sealed class ThrottleStepType : IStepType
    {
        public const string TypeName = "throttle";

        private readonly EventLog events;

        public ThrottleStepType(EventLog events) => this.events = events;

        public string Name => TypeName;

        public string Describe()
            => "Set the throttle of the plan's vessel to params.value (0..1, required). Completes on the same frame. The value stays in " +
               "the later steps and after the plan completes; when the plan ends by planner_abort, step_failed, timeout, reload, " +
               "part_loss, no_thrust, overheat, tumble or flip the throttle is set to 0 (event throttle_cut). On rails in a warp step it reads 0 and warp puts it " +
               "back when it completes; if the plan ends before that it may stay 0. An ascend, circularize, execute_node or approach step " +
               "sets the throttle itself while it runs and leaves it at 0 when it completes, and a dock step keeps it at 0, so a value " +
               "set before them does not carry over. Fails the plan " +
               "(step_failed) when the plan's vessel no longer exists or is not controllable (no working control source: no crew, " +
               "power or signal); the failing step changes nothing. " + PhysicsStepText.Rails;

        public IStepRun Create(Dictionary<string, object> parameters) => new ThrottleRun(events, ControlArgs.Throttle(parameters));

        private sealed class ThrottleRun : IStepRun, IPhysicsStep
        {
            private readonly EventLog events;
            private readonly double value;

            public ThrottleRun(EventLog events, double value)
            {
                this.events = events;
                this.value = value;
            }

            public bool NeedsPhysics(Vessel vessel) => true;

            public void Begin(StepContext context)
            {
                Vessel vessel = ControlStep.RequireControllable(context);
                ThrottleControl.CutAtEnd(context.Plan, events, context.PlanId);
                ThrottleControl.Write(vessel, value);
            }

            public StepResult Judge(StepContext context) => StepResult.Done;

            public void Control(FlightCtrlState state, StepContext context)
            {
                // No input: the throttle is the game's own value.
            }

            public void End(string reason)
            {
            }
        }
    }
}
