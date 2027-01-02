using KspBridge.Mod.Core;
using KspBridge.Mod.Modules.Ascent;
using KspBridge.Mod.Modules.Control;
using KspBridge.Mod.Modules.Flight;
using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Docking
{
    /// <summary>Step "approach": brings the vessel close to its target with the main engines and stops it there.</summary>
    internal sealed class ApproachStepType : IStepType
    {
        public const string TypeName = "approach";

        private readonly EventLog events;
        private readonly Func<StepContext, IApproachWorld> worldOf;

        public ApproachStepType(EventLog events, Func<StepContext, IApproachWorld> worldOf)
        {
            this.events = events;
            this.worldOf = worldOf;
        }

        public string Name => TypeName;

        public string Describe()
            => "Fly close to the target vessel or docking port with the main engines and stop there. " +
               ActiveVesselStepText.Requirement + "Set the target first with set_target (a vessel or a docking port). Optional params: distance_m (stopping distance, > 0, default 50) and " +
               "max_speed_mps (limit of the closing speed, > 0, default 5; the step keeps it at most 0.5 m/s above this, slowing " +
               "down first when it starts faster). For a docking port it goes to the point distance_m in front of the port along " +
               "its axis; for a vessel it goes toward the vessel. Turns SAS off; the step steers and sets the throttle until it " +
               "ends. Fails the plan (step_failed) at the start, leaving throttle, SAS and attitude hold as they were, when there " +
               "is no target, the target is a celestial body, the target vessel is not loaded or orbits another body, either " +
               "vessel is landed, splashed or on the pad, the vessel is not controllable, or no engine is running (activate one " +
               "first). Completes when the vessel is within 10% of distance_m of the point in front of the port (port target) or " +
               "within distance_m of the target (vessel target) and the relative speed is at most 0.5 m/s: throttle 0, event " +
               "approach_completed (distance_m, min_distance_m, relative_speed_mps), and the plan goes on holding the attitude of " +
               "that moment (hold type attitude). Fails it while running (step_failed, throttle 0) when the target goes away or " +
               "changes (the game turns a port target into its vessel beyond 200 m), the target vessel is no longer loaded, the " +
               "vessel becomes not controllable or no engine runs. step_progress: distance_m (own reference point to target), " +
               "arrival_distance_m (to the point the step goes to), relative_speed_mps, closing_speed_mps (+ while coming " +
               "closer), throttle (the last one the step set). " + ThrustStepText.RailsWarp;

        public IStepRun Create(Dictionary<string, object> parameters)
            => new ApproachRun(events, worldOf, ApproachArgs.Read(parameters));

        private sealed class ApproachRun : IStepRun, IStepProgress, IActiveVesselStep, IThrustStep
        {
            private readonly EventLog events;
            private readonly Func<StepContext, IApproachWorld> worldOf;
            private readonly ApproachLogic logic;

            /// <summary>Null until the step has started.</summary>
            private IApproachWorld world;

            private ApproachTarget started;
            private double throttle;

            public ApproachRun(EventLog events, Func<StepContext, IApproachWorld> worldOf, ApproachArgs args)
            {
                this.events = events;
                this.worldOf = worldOf;
                logic = new ApproachLogic(args);
            }

            public bool RequiresActiveVessel => true;

            public void Begin(StepContext context)
            {
                IApproachWorld game = worldOf(context);
                started = ApproachStart.Run(game, context.Plan);
                world = game;
            }

            public StepResult Judge(StepContext context)
            {
                string failure = Failure();
                if (failure != null)
                {
                    Command(0);
                    return StepResult.Failed(failure);
                }

                ApproachCraft craft = world.ReadCraft();
                ApproachTick tick = logic.Tick(world.ReadMotion(), craft);
                Command(tick.Throttle);
                if (!tick.IsDone)
                    return StepResult.Running;
                Complete(context, tick.Values, craft.Attitude);
                return StepResult.Done;
            }

            public void Control(FlightCtrlState state, StepContext context)
            {
                if (world == null)
                    return;
                Vec command = logic.Steer(world.ReadCraft());
                state.pitch = (float)command.X;
                state.roll = (float)command.Y;
                state.yaw = (float)command.Z;
            }

            public Dictionary<string, object> Progress(StepContext context)
            {
                if (world == null || !IsStartTarget(world.ReadTarget()))
                    return null;
                ApproachValues values = logic.Measure(world.ReadMotion());
                return new Dictionary<string, object>
                {
                    ["distance_m"] = values.DistanceM,
                    ["arrival_distance_m"] = values.ArrivalDistanceM,
                    ["relative_speed_mps"] = values.RelativeSpeedMps,
                    ["closing_speed_mps"] = values.ClosingSpeedMps,
                    ["throttle"] = throttle,
                };
            }

            public void End(string reason)
            {
            }

            private string Failure()
            {
                ApproachTarget target = world.ReadTarget();
                if (target == null)
                    return "there is no target any more";
                if (!IsStartTarget(target))
                    return "the target changed";
                if (!target.IsLoaded)
                    return "the target vessel is no longer loaded";
                if (!world.ReadIsControllable())
                    return "the vessel is not controllable";
                if (!world.ReadHasRunningEngine())
                    return "no engine is running";
                return null;
            }

            private bool IsStartTarget(ApproachTarget target)
                => target != null && ReferenceEquals(target.Identity, started.Identity);

            private void Command(double value)
            {
                throttle = value;
                world.WriteThrottle(value);
            }

            private void Complete(StepContext context, ApproachValues values, VesselAttitude attitude)
            {
                events.Add("approach_completed", context.PlanId, new Dictionary<string, object>
                {
                    ["distance_m"] = values.DistanceM,
                    ["min_distance_m"] = logic.MinDistanceM,
                    ["relative_speed_mps"] = values.RelativeSpeedMps,
                });
                AoaLimit.PitchHeading(attitude.Nose, attitude.Frame.Up, attitude.Frame.North, attitude.Frame.East, 0,
                    out double pitch, out double heading);
                context.Plan.SetHold(new AttitudeHold(AttitudeTarget.PitchHeading(pitch, heading, null)), TypeName);
            }
        }
    }
}
