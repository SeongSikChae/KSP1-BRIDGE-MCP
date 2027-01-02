using KspBridge.Mod.Core;
using KspBridge.Mod.Modules.Flight;
using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Docking
{
    /// <summary>Step "dock": turns a docking port of the vessel to face the target port and brings it in with RCS.</summary>
    internal sealed class DockStepType : IStepType
    {
        public const string TypeName = "dock";

        private readonly Func<StepContext, IDockWorld> worldOf;

        public DockStepType(Func<StepContext, IDockWorld> worldOf) => this.worldOf = worldOf;

        public string Name => TypeName;

        public string Describe()
            => "Dock a docking port of the vessel to the target docking port with RCS. " + ActiveVesselStepText.Requirement +
               "Set the target first with set_target (a docking port; it can only be set within 200 m, so approach the target vessel first when it is farther). Params: " +
               "part_id (required, the part of the active vessel that has the port to dock with, an integer from 0 to " +
               "4294967295), module_index (required, the port's module number in that part, an integer >= 0), max_speed_mps " +
               "(limit of the closing speed while the ports are not being acquired, > 0, default 1) and final_speed_mps (that " +
               "limit within the last 1 m of axial distance, > 0 and at most max_speed_mps, default 0.2; a max_speed_mps below " +
               "0.2 needs final_speed_mps too). Except while the ports are being acquired (port state Acquire or Acquire " +
               "(dockee): the game then pulls the two ports together and the closing speed can grow beyond these limits), the " +
               "step keeps the closing speed at most 0.1 m/s above max_speed_mps and at most 0.05 m/s above final_speed_mps " +
               "within the last 1 m, slowing down first when it starts faster. When it starts it takes the port as the control " +
               "point (Control from Here), turns SAS off, turns RCS on and sets the throttle to 0; then it sets the attitude " +
               "and the RCS translation until it ends. Fails the plan (step_failed) at the start, leaving control point, SAS, RCS and " +
               "attitude hold as they were, when there is no target, the target is not a docking port, its vessel is not " +
               "loaded or orbits another body, part_id and module_index name no docking port of the active vessel, the two " +
               "ports cannot dock (both must be Ready, of a common size, with matching gender and snap rotation), the vessel is " +
               "landed, splashed or on the pad or is not controllable, or the port is not in front of the target port (axial " +
               "distance <= 0). It fails that way too in physics time warp while the target vessel is on rails, because the warp " +
               "keeps it there: release the warp first (set_time_warp rate 1). " +
               "Within the last 1 m it closes in only while the ports are aligned (axis angle <= 3 degrees, " +
               "lateral offset <= 0.05 m). There is no other completion: when the ports dock, the plan ends with end reason " +
               "docked (give the step a timeout_s for when they do not). Fails it while running (step_failed, no translation) " +
               "when the target goes away or changes, the target vessel is no longer loaded, either port is gone or leaves the " +
               "states Ready, Acquire and Acquire (dockee) without docking, or the vessel becomes not controllable. " +
               "step_progress, measured from " +
               "the port of part_id and module_index: axial_distance_m (along the target port's axis, + in front of it), " +
               "lateral_offset_m (distance from that axis), axis_angle_deg (between the port's forward and the reverse of the " +
               "target port's), closing_speed_mps (+ while coming closer), relative_speed_mps. " + ThrustStepText.RailsWarp;

        public IStepRun Create(Dictionary<string, object> parameters) => new DockRun(worldOf, DockArgs.Read(parameters));

        private sealed class DockRun : IStepRun, IStepProgress, IActiveVesselStep, IThrustStep
        {
            private readonly Func<StepContext, IDockWorld> worldOf;
            private readonly DockArgs args;
            private readonly DockLogic logic;

            /// <summary>Null until the step has started.</summary>
            private IDockWorld world;

            private DockPair started;

            public DockRun(Func<StepContext, IDockWorld> worldOf, DockArgs args)
            {
                this.worldOf = worldOf;
                this.args = args;
                logic = new DockLogic(args);
            }

            public bool RequiresActiveVessel => true;

            public void Begin(StepContext context)
            {
                IDockWorld game = worldOf(context);
                started = DockStart.Run(game, context.Plan, args);
                world = game;
            }

            /// <summary>Never done: docking ends the plan from the game's coupling event.</summary>
            public StepResult Judge(StepContext context)
            {
                string failure = Failure(out _);
                if (failure != null)
                    return StepResult.Failed(failure);
                world.WriteThrottle(0);
                return StepResult.Running;
            }

            public void Control(FlightCtrlState state, StepContext context)
            {
                if (world == null)
                    return;
                state.mainThrottle = 0;
                if (Failure(out DockPort control) != null)
                {
                    Translate(state, Vec.Zero);
                    return;
                }

                DockSteering steering = logic.Steer(world.ReadMotion(control), world.ReadCraft(), context.UT);
                state.pitch = (float)steering.Rotation.X;
                state.roll = (float)steering.Rotation.Y;
                state.yaw = (float)steering.Rotation.Z;
                Translate(state, steering.Translation);
            }

            public Dictionary<string, object> Progress(StepContext context)
            {
                if (world == null || !IsStartTarget(world.ReadTarget()))
                    return null;
                DockPort control = world.ReadControlPort(args.PartId, args.ModuleIndex);
                if (!IsSamePort(control, started.Control))
                    return null;
                DockValues values = DockLogic.Measure(world.ReadMotion(control));
                return new Dictionary<string, object>
                {
                    ["axial_distance_m"] = values.AxialDistanceM,
                    ["lateral_offset_m"] = values.LateralOffsetM,
                    ["axis_angle_deg"] = values.AxisAngleDeg,
                    ["closing_speed_mps"] = values.ClosingSpeedMps,
                    ["relative_speed_mps"] = values.RelativeSpeedMps,
                };
            }

            public void End(string reason)
            {
            }

            /// <summary>Why the step cannot go on; null when it can.</summary>
            /// <param name="control">The control port as it is now; set only when the step can go on.</param>
            private string Failure(out DockPort control)
            {
                control = null;
                DockTarget target = world.ReadTarget();
                if (target == null)
                    return "there is no target any more";
                if (target.IsPort && !target.IsLoaded)
                    return "the target vessel is no longer loaded";
                if (!IsStartTarget(target))
                    return "the target changed";
                DockPort port = world.ReadControlPort(args.PartId, args.ModuleIndex);
                if (!IsSamePort(port, started.Control))
                    return "the control port is gone";
                if (!CanStillDock(port.State))
                    return "the control port is " + port.State;
                if (!CanStillDock(target.Port.State))
                    return "the target port is " + target.Port.State;
                if (!world.ReadIsControllable())
                    return "the vessel is not controllable";
                control = port;
                return null;
            }

            /// <summary>The same port module, still on the same vessel.</summary>
            private bool IsStartTarget(DockTarget target)
                => target != null && IsSamePort(target.Port, started.Target.Port)
                    && ReferenceEquals(target.Craft, started.Target.Craft);

            private static bool IsSamePort(DockPort now, DockPort before)
                => now != null && ReferenceEquals(now.Identity, before.Identity);

            private static bool CanStillDock(string state)
                => state == "Ready" || state == "Acquire" || state == "Acquire (dockee)";

            /// <summary>The game's X and Z axes point to the vessel's left and tail, its Y to the top.</summary>
            private static void Translate(FlightCtrlState state, Vec input)
            {
                state.X = (float)-input.X;
                state.Y = (float)input.Z;
                state.Z = (float)-input.Y;
            }
        }
    }
}
