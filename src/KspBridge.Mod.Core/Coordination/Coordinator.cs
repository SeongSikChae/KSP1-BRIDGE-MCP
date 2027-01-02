using System;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;

namespace KspBridge.Mod.Core
{
    /// <summary>Plan operations modules may use.</summary>
    public interface ICoordinator
    {
        /// <summary>A plan is running on some vessel; waiting plans do not count.</summary>
        bool Running { get; }

        /// <summary>
        /// Validates and accepts a plan ({"steps":[{"type","params","timeout_s"}],"abort_on":{...},"part_id":n,
        /// "start":{"separated_from":n}}). Returns the plan summary.
        /// </summary>
        Dictionary<string, object> Submit(Dictionary<string, object> plan, bool replace);

        /// <summary>
        /// Ends every running or waiting plan with <paramref name="reason"/>. Returns the summary of one of them with all of
        /// them in plans, or null when there is none.
        /// </summary>
        Dictionary<string, object> Abort(string reason, string detail);

        /// <summary>The id of the plan running on the vessel with <paramref name="vesselId"/>; null when there is none.</summary>
        int? RunningPlanOn(uint vesselId);

        /// <summary>persistentId of every vessel that has had a running or waiting plan in this flight.</summary>
        IReadOnlyCollection<uint> PlannedVesselIds { get; }

        /// <summary>Ends the running or waiting plan <paramref name="planId"/> with <paramref name="reason"/>, if there is one.</summary>
        void End(int planId, string reason, string detail);
    }

    /// <summary>
    /// Runs submitted plans step by step on physics frames, one running plan per vessel: asks the guards, begins the step,
    /// applies its timeout, asks it to judge itself, and moves on or ends the plan. A plan with a start condition waits until
    /// its parts have separated and its vessel is controllable. A step that needs physics is not begun while the plan's vessel
    /// is on rails, and fails during rails time warp. A step that moves the vessel with thrust fails during rails time warp
    /// too, but does not wait for a vessel on rails. Keeps running regardless of the Planner (LLM) being slow or gone.
    /// KSP-independent except through the injected clock/world/readiness, so the state machine is unit-tested.
    /// </summary>
    public sealed class Coordinator : ICoordinator
    {
        // How long the next step waits for the vessel the plan has just moved to to become controllable.
        private const double ControllableWaitS = 1;

        private const string RailsWarpRefusal =
            "the game is in rails time warp, so the step was not run; release the warp first (set_time_warp rate 1), then " +
            "submit the plan again";

        private readonly StepRegistry registry;
        private readonly EventLog events;
        private readonly Func<double> clock;
        private readonly IPlanWorld world;
        private readonly Func<string> blockReason;
        private readonly Func<int> sessionId;
        private readonly GuardRegistry guards;
        private readonly TranslationStatus translation;
        private readonly PlannedVessels planned;

        // Running and waiting plans, in the order they were submitted (ascending id).
        private readonly List<Plan> plans = new List<Plan>();

        public Coordinator(StepRegistry registry, EventLog events, Func<double> clock, IPlanWorld world,
            Func<string> blockReason, Func<int> sessionId, GuardRegistry guards = null, TranslationStatus translation = null,
            PlannedVessels planned = null)
        {
            this.planned = planned ?? new PlannedVessels();
            this.guards = guards ?? new GuardRegistry();
            this.translation = translation;
            this.registry = registry;
            this.events = events;
            this.clock = clock;
            this.world = world;
            this.blockReason = blockReason;
            this.sessionId = sessionId;
        }

        /// <summary>Raised each time a plan starts running (the Controller attaches).</summary>
        public event Action PlanStarted;

        /// <summary>Raised each time a plan ends, waiting ones included, with the end reason (the Controller detaches).</summary>
        public event Action<string> PlanEnded;

        public int NextPlanId { get; set; } = 1;

        public bool Running => plans.Exists(p => p.Phase == PlanPhase.Running);

        /// <summary>
        /// Summary of the last ended plan (of plans that ended together, the one with the largest id) and the flight session
        /// it ran in.
        /// </summary>
        public Dictionary<string, object> LastSummary { get; set; }
        public int LastSession { get; set; } = -1;

        /// <summary>
        /// The plan running on the active vessel, without progress values (get_status reads it; it never calls a step's
        /// progress report).
        /// </summary>
        public Dictionary<string, object> CurrentSummary => Current()?.ToDict();

        /// <summary>The plan running on the active vessel with progress values at the current UT (get_plan current).</summary>
        public Dictionary<string, object> CurrentSummaryWithProgress() => Current()?.ToDict(SafeClock());

        /// <summary>Every running or waiting plan with progress values, in id order (get_plan plans).</summary>
        public List<object> PlanListWithProgress()
        {
            double now = SafeClock();
            return plans.Select(p => (object)p.ToDict(now)).ToList();
        }

        /// <summary>The current plan, or the last ended one if it ran in the flight session <paramref name="sessionId"/>.</summary>
        public Dictionary<string, object> StatusSummary(int sessionId)
            => CurrentSummary ?? (LastSession == sessionId ? LastSummary : null);

        /// <summary>The vessels of the running plans, in plan id order.</summary>
        public IReadOnlyList<IPlanVessel> ControlledVessels
            => plans.Where(p => p.Phase == PlanPhase.Running).Select(p => p.Vessel).ToList();

        public Dictionary<string, object> Submit(Dictionary<string, object> body, bool replace)
        {
            string blocked = blockReason();
            if (blocked != null)
                throw BridgeException.NotReady(blocked);
            if (translation != null && translation.IsActive(clock()))
                throw BridgeException.BadRequest("an RCS translation is running (set_rcs): stop it with stop_translation or state \"off\" before submitting a plan");

            List<object> steps = body.Arr("steps", required: true);
            if (steps.Count == 0)
                throw BridgeException.BadRequest("'steps' must not be empty");

            Plan plan = new Plan { World = world, SessionId = sessionId(), SubmittedUT = clock(), AbortOn = ParseAbortOn(body) };
            for (int i = 0; i < steps.Count; i++)
            {
                if (!(steps[i] is Dictionary<string, object> step))
                    throw BridgeException.BadRequest("steps[" + i + "] must be an object");
                string type = step.Str("type", required: true);
                IStepType stepType = registry.Find(type)
                    ?? throw BridgeException.BadRequest("steps[" + i + "]: unknown step type '" + type + "' (see list_step_types)");
                Dictionary<string, object> parameters = step.Obj("params") ?? new Dictionary<string, object>();
                double? timeout = step.Num("timeout_s");
                if (timeout.HasValue && !(timeout.Value > 0))
                    throw BridgeException.BadRequest("steps[" + i + "].timeout_s must be > 0");
                IStepRun run;
                try
                {
                    run = stepType.Create(parameters);
                }
                catch (BridgeException ex)
                {
                    throw new BridgeException(ex.Code, "steps[" + i + "] (" + type + "): " + ex.Message);
                }
                plan.Steps.Add(new PlanStep
                {
                    Type = type,
                    Parameters = parameters,
                    TimeoutS = timeout,
                    Run = run,
                    Context = new StepContext(parameters),
                });
            }

            PlanTarget target = PlanTarget.Parse(body);
            Track(clock());
            plan.PartId = target.PartId;
            plan.Start = target.Start;
            plan.Vessel = target.PartId is uint partId
                ? world.FindByPart(partId)
                    ?? throw BridgeException.BadRequest("part_id: no loaded vessel has the part " + partId)
                : world.Active;
            if (plan.Start != null && world.FindByPart(plan.Start.SeparatedFrom) == null)
                throw BridgeException.BadRequest("start.separated_from: no loaded vessel has the part " + plan.Start.SeparatedFrom);
            plan.Separated = plan.Start != null && PartsAreApart(plan);
            bool startsNow = plan.Start == null || (plan.Separated && plan.Vessel.Controllable);

            Plan warping = startsNow ? FindRailsWarpOnAnotherVessel(plan.Vessel) : null;
            if (warping != null)
            {
                throw BridgeException.BadRequest("plan " + warping.Id + " is in rails warp on another vessel; abort it or submit "
                    + "after its warp step");
            }

            Plan busy = startsNow ? FindRunning(plan.Vessel) : null;
            if (busy != null)
            {
                if (!replace)
                    throw BridgeException.BadRequest("plan " + busy.Id + " is running; abort it or submit with replace=true");
                Finish(busy, EndReasons.PlannerAbort, "replaced by a new plan");
            }

            plan.Id = NextPlanId++;
            PlanScope scope = new PlanScope(this, plan);
            for (int i = 0; i < plan.Steps.Count; i++)
            {
                StepContext context = plan.Steps[i].Context;
                context.Plan = scope;
                context.PlanId = plan.Id;
                context.StepIndex = i;
            }

            plans.Add(plan);
            planned.Add(plan.Vessel);
            events.Add("plan_submitted", plan.Id, new Dictionary<string, object> { ["steps"] = plan.Steps.Count });
            if (startsNow)
                StartRunning(plan);
            else
                plan.State = "waiting";
            return plan.ToDict(SafeClock());
        }

        /// <summary>The plan's abort_on with every known key: what the plan says, otherwise the guard's default.</summary>
        private Dictionary<string, bool> ParseAbortOn(Dictionary<string, object> body)
        {
            Dictionary<string, bool> values = new Dictionary<string, bool>(StringComparer.Ordinal);
            foreach (GuardOption option in guards.Options)
                values[option.Key] = option.Default;
            Dictionary<string, object> given = body.Obj("abort_on");
            if (given == null)
                return values;
            foreach (KeyValuePair<string, object> pair in given)
            {
                if (!values.ContainsKey(pair.Key))
                {
                    throw BridgeException.BadRequest("abort_on: unknown key '" + pair.Key + "' (one of "
                        + string.Join(", ", values.Keys) + ")");
                }
                values[pair.Key] = pair.Value is bool on
                    ? on
                    : throw BridgeException.BadRequest("abort_on." + pair.Key + " must be a boolean");
            }
            return values;
        }

        public Dictionary<string, object> Abort(string reason, string detail)
        {
            if (plans.Count == 0)
                return null;
            Plan representative = Current() ?? plans[0];
            return AbortPlans(plans.ToList(), representative, reason, detail);
        }

        /// <summary>
        /// Ends the running or waiting plan <paramref name="planId"/> with <paramref name="reason"/>. Returns its summary, also
        /// listed in plans, or null when there is no such plan.
        /// </summary>
        public Dictionary<string, object> AbortPlan(int planId, string reason, string detail)
        {
            Plan plan = plans.Find(p => p.Id == planId);
            return plan == null ? null : AbortPlans(new List<Plan> { plan }, plan, reason, detail);
        }

        public void End(int planId, string reason, string detail) => AbortPlan(planId, reason, detail);

        public int? RunningPlanOn(uint vesselId)
            => plans.Find(p => p.Phase == PlanPhase.Running && p.Vessel.Id == vesselId)?.Id;

        public IReadOnlyCollection<uint> PlannedVesselIds => planned.Ids;

        /// <summary>One physics frame.</summary>
        public void FixedUpdate()
        {
            // A translation on a vessel that is on rails never gets its control callback, so its end is noticed here.
            translation?.IsActive(clock());
            if (plans.Count == 0)
                return;
            double ut = clock();
            Track(ut);
            // Before the out of range judgement, which reads the vessel's range.
            RecordPlanVessels();
            // Handling one plan can end others, so the passes go over a copy and look at each plan's phase again.
            Plan[] open = plans.ToArray();
            // Before the waiting plans are judged: the parts of an unloaded vessel are not found any more.
            EndOutOfRange(open);
            StartWaiting(open);
            foreach (Plan plan in open)
            {
                if (plan.Phase == PlanPhase.Running)
                    Advance(plan, ut);
            }
            // A step can split a vessel while it advances.
            RecordPlanVessels();
        }

        /// <summary>
        /// Called from the OnFlyByWire of <paramref name="vessel"/>: the hold of the plan running on it writes first (also
        /// between steps), then the running step, so a step that writes an axis itself wins.
        /// </summary>
        public void Control(IPlanVessel vessel, FlightCtrlState state)
        {
            Plan plan = FindRunning(vessel);
            if (plan == null || plan.ControlFailure != null)
                return;
            try
            {
                plan.Hold?.Control(state, vessel.Vessel);
                PlanStep step = plan.CurrentStep;
                if (step != null && step.Begun)
                    step.Run.Control(state, step.Context);
            }
            catch (Exception ex)
            {
                // Judged on the next physics frame; never throw into KSP's input pipeline.
                plan.ControlFailure = ex.GetType().Name + ": " + ex.Message;
            }
        }

        private Plan Current() => FindRunning(world.Active);

        private Plan FindRunning(IPlanVessel vessel)
            => plans.Find(p => p.Phase == PlanPhase.Running && ReferenceEquals(p.Vessel, vessel));

        private Plan FindRailsWarpOnAnotherVessel(IPlanVessel vessel)
            => plans.Find(p => p.Phase == PlanPhase.Running && !ReferenceEquals(p.Vessel, vessel)
                && p.CurrentStep is PlanStep step && step.Begun && step.Run is IRailsStep rails && rails.InRailsWarp);

        /// <summary>Follows the target parts to their vessels and notes the waiting plans whose parts have come apart.</summary>
        private void Track(double ut)
        {
            foreach (Plan plan in plans)
            {
                IPlanVessel before = plan.Vessel;
                plan.Vessel = plan.VesselNow;
                if (plan.Phase == PlanPhase.Running)
                {
                    if (!ReferenceEquals(before, plan.Vessel))
                        plan.MovedUT = ut;
                }
                else if (!plan.Separated)
                {
                    plan.Separated = PartsAreApart(plan);
                }
            }
        }

        private void RecordPlanVessels()
        {
            foreach (Plan plan in plans)
                planned.Add(plan.VesselNow);
        }

        private bool PartsAreApart(Plan plan)
        {
            IPlanVessel target = world.FindByPart(plan.PartId.Value);
            IPlanVessel reference = world.FindByPart(plan.Start.SeparatedFrom);
            return target != null && reference != null && !ReferenceEquals(target, reference);
        }

        private void EndOutOfRange(Plan[] open)
        {
            foreach (Plan plan in open)
            {
                if (plan.Phase != PlanPhase.Ended && plan.Vessel.OutOfRangeDistanceM is double distance)
                {
                    Finish(plan, EndReasons.OutOfRange, "the plan's vessel is out of physics range, "
                        + distance.ToString("0", CultureInfo.InvariantCulture) + " m from the active vessel");
                }
            }
        }

        private void StartWaiting(Plan[] open)
        {
            foreach (Plan plan in open)
            {
                if (plan.Phase != PlanPhase.Waiting)
                    continue;
                uint partId = plan.PartId.Value;
                uint referenceId = plan.Start.SeparatedFrom;
                if (world.FindByPart(partId) == null)
                {
                    Finish(plan, EndReasons.StartFailed, "the target part " + partId + " was destroyed");
                }
                else if (!plan.Separated && world.FindByPart(referenceId) == null)
                {
                    Finish(plan, EndReasons.StartFailed,
                        "the part " + referenceId + " of start.separated_from was destroyed before the separation");
                }
                else if (plan.Separated && plan.Vessel.Controllable)
                {
                    Plan busy = FindRunning(plan.Vessel);
                    if (busy != null)
                    {
                        Finish(plan, EndReasons.StartFailed, "plan " + busy.Id + " is already running on the plan's vessel");
                    }
                    else
                    {
                        plan.State = "running";
                        StartRunning(plan);
                    }
                }
            }
        }

        private void StartRunning(Plan plan)
        {
            plan.Phase = PlanPhase.Running;
            StartGuards(plan);
            PlanStarted?.Invoke();
        }

        private void Advance(Plan plan, double ut)
        {
            PlanStep step = plan.CurrentStep;
            step.Context.UT = ut;
            step.Context.Vessel = plan.Vessel.Vessel;

            try
            {
                if (EndedByGuard(plan, step))
                    return;

                if (plan.ControlFailure != null)
                {
                    // Also before Begin: a hold can fail between steps, and the next step must not act on the vessel then.
                    FailStep(plan, step, "control error: " + plan.ControlFailure);
                    return;
                }

                bool thrustInRailsWarp = !step.Begun && step.Run is IThrustStep && world.RailsWarp;
                if (step.Run is IActiveVesselStep activeOnly && activeOnly.RequiresActiveVessel
                    && !ReferenceEquals(plan.Vessel, world.Active))
                {
                    const string notActive = "the plan's vessel is not the active vessel";
                    RefuseStep(plan, step, ut, thrustInRailsWarp ? notActive + "; " + RailsWarpRefusal : notActive);
                    return;
                }

                if (thrustInRailsWarp)
                {
                    RefuseStep(plan, step, ut, RailsWarpRefusal);
                    return;
                }

                if (!step.Begun)
                {
                    // A vessel that has just split off is not controllable for a few frames.
                    if (plan.MovedUT.HasValue && !plan.Vessel.Controllable && ut - plan.MovedUT.Value < ControllableWaitS)
                        return;
                    plan.MovedUT = null;
                    if (step.Run is IPhysicsStep physics && physics.NeedsPhysics(step.Context.Vessel))
                    {
                        if (world.RailsWarp)
                        {
                            RefuseStep(plan, step, ut, RailsWarpRefusal);
                            return;
                        }
                        if (plan.Vessel.OnRails)
                            return;
                    }
                    MarkStarted(plan, step, ut);
                    step.Run.Begin(step.Context);
                    if (plan.Phase == PlanPhase.Ended)
                        return;   // Begin raised a game event that ended the plan (e.g. a scene load)
                }

                if (step.TimeoutS.HasValue && step.Context.Elapsed > step.TimeoutS.Value)
                {
                    step.Message = "timed out after " + step.TimeoutS.Value.ToString(CultureInfo.InvariantCulture) + " s";
                    Finish(plan, EndReasons.Timeout, "step " + plan.StepIndex + " (" + step.Type + ") " + step.Message);
                    return;
                }

                StepResult result = step.Run.Judge(step.Context);
                if (plan.Phase == PlanPhase.Ended)
                    return;
                if (result.Status == StepStatus.Done)
                {
                    // A plan never completes over trouble its own last step caused on this frame.
                    if (plan.StepIndex + 1 >= plan.Steps.Count && EndedByGuard(plan, step))
                        return;
                    CompleteStep(plan, step, ut);
                }
                else if (result.Status == StepStatus.Failed)
                    FailStep(plan, step, result.Message);
            }
            catch (Exception ex)
            {
                if (plan.Phase != PlanPhase.Ended)
                    FailStep(plan, step, ex.GetType().Name + ": " + ex.Message);
            }
        }

        private void MarkStarted(Plan plan, PlanStep step, double ut)
        {
            step.Begun = true;
            step.State = "running";
            step.StartUT = ut;
            step.Context.StartUT = ut;
            plan.State = "running";
            events.Add("step_started", plan.Id, new Dictionary<string, object> { ["index"] = plan.StepIndex, ["type"] = step.Type });
        }

        /// <summary>Fails a step that must not act on the vessel; one that has not begun gets no Begin.</summary>
        private void RefuseStep(Plan plan, PlanStep step, double ut, string message)
        {
            if (!step.Begun)
            {
                // The step ends here, so Finish does not call End on a run that never began: a warp step's End would stop a time
                // warp that is not its own.
                MarkStarted(plan, step, ut);
                step.State = "failed";
                step.EndUT = ut;
            }
            FailStep(plan, step, message);
        }

        private Dictionary<string, object> AbortPlans(List<Plan> ending, Plan representative, string reason, string detail)
        {
            foreach (Plan plan in ending)
            {
                // Ending one plan can end others through a game event.
                if (plan.Phase != PlanPhase.Ended)
                    Finish(plan, reason, detail);
            }
            Dictionary<string, object> summary = representative.ToDict();
            summary["plans"] = ending.Select(p => (object)p.ToDict()).ToList();
            return summary;
        }

        private void StartGuards(Plan plan)
        {
            foreach (GuardRegistration registration in guards.Guards)
            {
                try
                {
                    IPlanGuard guard = registration.Create(plan);
                    plan.Guards.Add(guard);
                    guard.Start(plan.Id);
                }
                catch (Exception ex)
                {
                    // The plan must not run unwatched; judged on the next physics frame.
                    plan.GuardFailure = plan.GuardFailure ?? ex.GetType().Name + ": " + ex.Message;
                }
            }
        }

        /// <summary>
        /// Asks every guard (each also records its own events) and ends the plan with the first trip, or fails the step when a
        /// guard could not do its work and no other tripped.
        /// </summary>
        private bool EndedByGuard(Plan plan, PlanStep step)
        {
            GuardTrip trip = null;
            string failure = plan.GuardFailure;
            foreach (IPlanGuard guard in plan.Guards)
            {
                try
                {
                    GuardTrip found = guard.Check(key => plan.AbortOn.TryGetValue(key, out bool on) && on);
                    trip = trip ?? found;
                }
                catch (Exception ex)
                {
                    failure = failure ?? ex.GetType().Name + ": " + ex.Message;
                }
            }
            if (trip != null)
                Finish(plan, trip.Reason, trip.Detail);
            else if (failure != null)
                FailStep(plan, step, "guard error: " + failure);
            return plan.Phase == PlanPhase.Ended;
        }

        private void StopGuards(Plan plan)
        {
            foreach (IPlanGuard guard in plan.Guards)
            {
                try
                {
                    guard.Stop();
                }
                catch (Exception ex)
                {
                    events.Add("plan_guard_error", plan.Id, new Dictionary<string, object>
                    {
                        ["guard"] = guard.GetType().Name,
                        ["message"] = ex.GetType().Name + ": " + ex.Message,
                    });
                }
            }
        }

        private void CompleteStep(Plan plan, PlanStep step, double ut)
        {
            step.State = "done";
            step.EndUT = ut;
            SafeEnd(step, EndReasons.Completed);
            events.Add("step_completed", plan.Id, new Dictionary<string, object> { ["index"] = plan.StepIndex, ["type"] = step.Type });
            plan.StepIndex++;
            if (plan.Phase != PlanPhase.Ended && plan.StepIndex >= plan.Steps.Count)
                Finish(plan, EndReasons.Completed, null);
        }

        private void FailStep(Plan plan, PlanStep step, string message)
        {
            step.Message = message;
            Finish(plan, EndReasons.StepFailed, "step " + plan.StepIndex + " (" + step.Type + "): " + message);
        }

        private void Finish(Plan plan, string reason, string detail)
        {
            // The part may have moved since the last frame; the ended plan shows the vessel it is on now.
            plan.Vessel = plan.VesselNow;
            planned.Add(plan.Vessel);
            double ut = SafeClock();
            PlanStep step = plan.CurrentStep;
            if (step != null && step.Begun && step.State == "running")
            {
                step.State = reason == EndReasons.StepFailed ? "failed" : "aborted";
                step.EndUT = ut;
                SafeEnd(step, reason);
            }
            plan.State = reason == EndReasons.Completed ? "completed" : "aborted";
            plan.EndReason = reason;
            plan.EndDetail = detail;
            plan.EndedUT = ut;
            plan.Phase = PlanPhase.Ended;
            plans.Remove(plan);

            ReleaseHold(plan, reason);
            RunEndActions(plan, reason);
            StopGuards(plan);

            KeepAsLast(plan);
            events.Add(reason == EndReasons.Completed ? "plan_completed" : "plan_aborted", plan.Id,
                new Dictionary<string, object> { ["end_reason"] = reason, ["detail"] = detail });
            PlanEnded?.Invoke(reason);
        }

        // Plans ending at the same UT ended together. Only equality is used: loading a save moves UT back.
        private void KeepAsLast(Plan plan)
        {
            // A summary handed over by a reload holds its numbers as double.
            if (LastSummary != null && LastSummary["ended_ut"] is double endedUt && endedUt == plan.EndedUT
                && Convert.ToInt32(LastSummary["id"], CultureInfo.InvariantCulture) > plan.Id)
                return;
            LastSummary = plan.ToDict();
            LastSession = plan.SessionId;
        }

        private bool ReleaseHold(Plan plan, string reason)
        {
            IPlanHold hold = plan.Hold;
            if (hold == null)
                return false;
            plan.Hold = null;
            events.Add("hold_released", plan.Id, new Dictionary<string, object>
            {
                ["reason"] = reason,
                ["hold"] = PlanProgress.DescribeHold(hold, out _),
            });
            return true;
        }

        private void RunEndActions(Plan plan, string reason)
        {
            foreach (PlanEndAction end in plan.EndActions)
            {
                try
                {
                    end.Action(reason);
                }
                catch (Exception ex)
                {
                    events.Add("plan_end_error", plan.Id, new Dictionary<string, object>
                    {
                        ["key"] = end.Key,
                        ["message"] = ex.GetType().Name + ": " + ex.Message,
                    });
                }
            }
        }

        /// <summary>One plan as its steps see it; its hold and end actions cannot be changed once it has ended.</summary>
        private sealed class PlanScope : IPlanScope
        {
            private readonly Coordinator coordinator;
            private readonly Plan plan;

            public PlanScope(Coordinator coordinator, Plan plan)
            {
                this.coordinator = coordinator;
                this.plan = plan;
            }

            public Vessel Vessel => plan.Vessel.Vessel;

            public bool OtherVesselPlanRunning
                => plan.Phase != PlanPhase.Ended
                    && coordinator.plans.Exists(p => p.Phase == PlanPhase.Running && !ReferenceEquals(p.Vessel, plan.Vessel));

            public IPlanHold Hold => plan.Hold;

            public void SetHold(IPlanHold hold, string reason)
            {
                if (hold == null)
                    throw new ArgumentNullException(nameof(hold));
                RequireRunning();
                coordinator.ReleaseHold(plan, reason);
                plan.Hold = hold;
            }

            public bool ReleaseHold(string reason)
            {
                RequireRunning();
                return coordinator.ReleaseHold(plan, reason);
            }

            public void AtEnd(string key, Action<string> action)
            {
                RequireRunning();
                if (!plan.EndActions.Exists(a => a.Key == key))
                    plan.EndActions.Add(new PlanEndAction { Key = key, Action = action });
            }

            private void RequireRunning()
            {
                if (plan.Phase == PlanPhase.Ended)
                    throw new InvalidOperationException("the plan has ended");
            }
        }

        private static void SafeEnd(PlanStep step, string reason)
        {
            try
            {
                step.Run.End(reason);
            }
            catch (Exception ex)
            {
                step.Message = (step.Message != null ? step.Message + "; " : "") + "end error: " + ex.Message;
            }
        }

        private double SafeClock()
        {
            try
            {
                return clock();
            }
            catch (Exception)
            {
                return 0;
            }
        }
    }
}
