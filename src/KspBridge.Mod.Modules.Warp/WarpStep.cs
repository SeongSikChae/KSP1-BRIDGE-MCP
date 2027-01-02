using KspBridge.Mod.Core;
using KspBridge.Mod.Modules.Flight;
using System;
using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Modules.Warp
{
    /// <summary>Step "warp": time-warps to a moment and completes there at rate 1, off rails. Gives no control input.</summary>
    internal sealed class WarpStepType : IStepType
    {
        public const string TypeName = "warp";

        private readonly EventLog events;

        /// <summary>The game every run uses; null for the running game.</summary>
        private readonly IWarpGame givenGame;

        /// <summary>Whether another vessel's flight rules rails warp out now; null for never.</summary>
        private readonly Func<bool> blockedByFlight;

        public WarpStepType(EventLog events, Func<bool> blockedByFlight = null)
        {
            this.events = events;
            this.blockedByFlight = blockedByFlight;
        }

        internal WarpStepType(EventLog events, IWarpGame game, Func<bool> blockedByFlight = null) : this(events, blockedByFlight)
            => givenGame = game;

        public string Name => TypeName;

        public string Describe()
            => "Time-warp to a moment and complete there at rate 1 and off rails. " + ActiveVesselStepText.Requirement +
               "While another vessel's plan is running, the step goes on as where no rails warp is possible (a rails warp already in " +
               "effect goes down to rate 1, physics_rate still applies) and goes back to rails warp when no other plan runs. " +
               "Rails warp is ruled out the same way (blocked: other_vessel_flight) while a vessel that has had a plan and is not " +
               "the active one is flying within physics range and is burning or inside an atmosphere; a rails warp in effect goes " +
               "down to rate 1. " +
               "Give exactly one target: params.seconds (> 0, game " +
               "seconds from the start of the step), params.ut (UT, s; a UT already past completes at once) or params.to (apoapsis, " +
               "periapsis or node, with optional params.lead_s >= 0 seconds before it, default 0). to node is the first maneuver node's " +
               "burn start (node UT − half the estimated burn time, as get_nodes shows it); put execute_node after it. The target UT is decided once when the step " +
               "starts: later thrust or drag does not move it. Optional params.max_rate (>= 1): highest rails rate, default the " +
               "game's highest. Uses rails warp as fast as the game allows and slows down before the target. Where the game allows no " +
               "rails warp (in the atmosphere, under acceleration, moving over the surface, ...) it goes on at rate 1 and warps again " +
               "by itself when possible; optional params.physics_rate (2, 3 or 4) uses physics warp up to that rate there (default " +
               "none; it makes physics frames longer). The rate is the step's while it runs: changes by the player or the game are " +
               "corrected (abort_plan to stop). Gives no control input; a held attitude rests on rails and goes on afterwards. The " +
               "throttle reads 0 on rails and is put back when the step completes. When the plan ends otherwise the rate goes to 1 " +
               "(event warp_released) and the throttle may stay 0. Event warp_completed: target_ut, ut, error_s, max_rails_rate, " +
               "max_physics_rate, real_s, blocked (why rails warp was not possible on the way), orbit_start and orbit_end (ut, apoapsis_m, periapsis_m, eccentricity, semi_major_axis_m of the active vessel at the first and the last physics frame), orbit_check (kept, or not_judged) and orbit_not_judged (the reasons, in the order they came: thrust, rcs, atmosphere, parts_lost, soi_change, landed). The orbit is judged only when none of these held at any physics frame of the step; it is kept when apoapsis and periapsis each differ between start and end by at most their orbit limit (periapsis: 10 m; apoapsis: how far 0.01 m/s of speed at periapsis moves the apoapsis of the start orbit, and never less than 10 m). An open orbit has no apoapsis: two open orbits compare periapsis only, one open orbit is a change. step_progress: target_ut, remaining_s, " +
               "time_warp, blocked. timeout_s is game time, so it also runs faster. Fails the plan (step_failed) when the orbit was judged and changed by more than those limits (no warp_completed then), when there is no " +
               "active vessel, or params.to is used while landed, splashed or on the pad, for the apoapsis of an open orbit or one " +
               "outside the sphere of influence, or for a periapsis an open orbit has passed; for to node also when maneuver nodes are " +
               "not usable, there is no node, the first node's time has passed, the game has no orbit after it, or the burn time " +
               "cannot be estimated.";

        public IStepRun Create(Dictionary<string, object> parameters)
        {
            WarpArgs args = WarpArgs.Parse(parameters);
            if (givenGame != null)
                return new WarpRun(events, args, givenGame, _ => { }, blockedByFlight);
            GameWarp game = new GameWarp();
            return new WarpRun(events, args, game, vessel => game.Vessel = vessel, blockedByFlight);
        }

        private sealed class WarpRun : IStepRun, IStepProgress, IActiveVesselStep, IRailsStep
        {
            private readonly EventLog events;
            private readonly IWarpGame game;
            private readonly Action<Vessel> useVessel;
            private readonly WarpSession session;

            /// <summary>Null until the step has started.</summary>
            private IPlanScope plan;

            private bool ended;
            private int planId;
            private int index;

            public WarpRun(EventLog events, WarpArgs args, IWarpGame game, Action<Vessel> useVessel, Func<bool> blockedByFlight)
            {
                this.events = events;
                this.game = game;
                this.useVessel = useVessel;
                session = new WarpSession(game, args, () => plan != null && plan.OtherVesselPlanRunning, blockedByFlight);
            }

            public bool RequiresActiveVessel => true;

            public bool InRailsWarp
            {
                get
                {
                    if (plan == null || ended)
                        return false;
                    WarpReading now = game.Read();
                    return now.Rails && now.Index > 0;
                }
            }

            public void Begin(StepContext context)
            {
                plan = context.Plan;
                planId = context.PlanId;
                index = context.StepIndex;
                useVessel(context.Vessel);
                session.Start(context.UT);
            }

            public StepResult Judge(StepContext context)
            {
                useVessel(context.Vessel);
                switch (session.Tick(context.UT))
                {
                    case WarpProgress.Failed:
                        return StepResult.Failed(session.Failure);
                    case WarpProgress.Arrived:
                        events.Add("warp_completed", planId, new Dictionary<string, object>
                        {
                            ["index"] = index,
                            ["target_ut"] = session.TargetUt,
                            ["ut"] = context.UT,
                            ["error_s"] = context.UT - session.TargetUt,
                            ["max_rails_rate"] = session.MaxRailsRate,
                            ["max_physics_rate"] = session.MaxPhysicsRate,
                            ["real_s"] = session.RealSeconds,
                            ["blocked"] = session.Blocked.Cast<object>().ToList(),
                            ["orbit_start"] = session.Check.StartOrbit.ToEvent(),
                            ["orbit_end"] = session.Check.EndOrbit.ToEvent(),
                            ["orbit_check"] = session.Check.Judged ? "kept" : "not_judged",
                            ["orbit_not_judged"] = session.Check.Reasons.Cast<object>().ToList(),
                        });
                        return StepResult.Done;
                    default:
                        return StepResult.Running;
                }
            }

            public Dictionary<string, object> Progress(StepContext context)
            {
                if (context.Vessel == null)
                    return null;
                return new Dictionary<string, object>
                {
                    ["target_ut"] = session.TargetUt,
                    ["remaining_s"] = session.Remaining(context.UT),
                    ["time_warp"] = FlightReport.TimeWarp(FlightSnapshot.Warp(context.Vessel)),
                    ["blocked"] = session.BlockedNow,
                };
            }

            public void Control(FlightCtrlState state, StepContext context)
            {
                // No input: the throttle is the game's own value and a held attitude is the plan's hold.
            }

            public void End(string reason)
            {
                ended = true;
                double? released = session.Stop();
                if (released.HasValue)
                {
                    events.Add("warp_released", planId, new Dictionary<string, object>
                    {
                        ["index"] = index,
                        ["reason"] = reason,
                        ["rate"] = released.Value,
                    });
                }
            }
        }
    }
}
