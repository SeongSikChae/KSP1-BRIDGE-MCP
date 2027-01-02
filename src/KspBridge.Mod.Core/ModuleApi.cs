using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Core
{
    /// <summary>
    /// A feature module in a logic generation. Modules add step types and request handlers without touching the core.
    /// Every public non-abstract implementation in a generation assembly is created and registered at start.
    /// </summary>
    public interface IBridgeModule
    {
        /// <summary>Route prefix (POST /api/{Name}/{op}); same name as the paired server module.</summary>
        string Name { get; }

        void Register(ModuleContext context);
    }

    /// <summary>A kind of plan step. The Coordinator judges it; the Controller lets it control the vessel.</summary>
    public interface IStepType
    {
        string Name { get; }

        /// <summary>Short description with parameters, shown to the Planner by list_step_types.</summary>
        string Describe();

        /// <summary>Validates <paramref name="parameters"/> and creates a run; throw BridgeException.BadRequest for bad input.</summary>
        IStepRun Create(Dictionary<string, object> parameters);
    }

    /// <summary>One step being executed.</summary>
    public interface IStepRun
    {
        /// <summary>Called once on the physics frame the step starts.</summary>
        void Begin(StepContext context);

        /// <summary>Called by the Coordinator every physics frame.</summary>
        StepResult Judge(StepContext context);

        /// <summary>Called by the Controller from the vessel's OnFlyByWire while the step runs.</summary>
        void Control(FlightCtrlState state, StepContext context);

        /// <summary>Called once when the step ends; <paramref name="reason"/> is completed, failed or the plan's end reason.</summary>
        void End(string reason);
    }

    /// <summary>
    /// Optional on an <see cref="IStepRun"/>: how far the step is from its goal, shown by get_plan (step_progress).
    /// Steps that do not implement it show null.
    /// </summary>
    public interface IStepProgress
    {
        /// <summary>Called on request (main thread) with the context's UT set to now; return null when there is nothing to show.</summary>
        Dictionary<string, object> Progress(StepContext context);
    }

    /// <summary>
    /// Control input a module keeps on the vessel for the rest of the plan, across steps (e.g. holding an attitude). A plan has
    /// at most one. The core calls it every frame of the vessel's OnFlyByWire before the running step, also between steps,
    /// and releases it when the plan ends for any reason.
    /// </summary>
    public interface IPlanHold
    {
        /// <summary>Writes the input. An exception fails the plan's current step on the next physics frame.</summary>
        void Control(FlightCtrlState state, Vessel vessel);

        /// <summary>What is held, shown by get_plan (hold) and the hold_released event.</summary>
        Dictionary<string, object> Describe();
    }

    /// <summary>
    /// Optional on an <see cref="IStepRun"/>: a step that works only on the active vessel. While it requires that and the plan's
    /// vessel is not the active one, the step fails, without Begin when it has not begun.
    /// </summary>
    public interface IActiveVesselStep
    {
        bool RequiresActiveVessel { get; }
    }

    /// <summary>What the description of every <see cref="IActiveVesselStep"/> says about the vessel it works on.</summary>
    public static class ActiveVesselStepText
    {
        public const string Requirement =
            "The plan's vessel must be the active vessel: when it is not, the step fails (step_failed), both at its start and " +
            "while it runs. ";
    }

    /// <summary>
    /// Optional on an <see cref="IStepRun"/>: a step whose change to the vessel may need the game to be simulating its physics.
    /// While it needs that and the plan's vessel is on rails, the step does not begin; during rails time warp it fails instead,
    /// without Begin.
    /// </summary>
    public interface IPhysicsStep
    {
        /// <summary>
        /// Asked every physics frame before the step begins; <paramref name="vessel"/> is the plan's vessel, null once it is
        /// destroyed.
        /// </summary>
        bool NeedsPhysics(Vessel vessel);
    }

    /// <summary>What the description of every <see cref="IPhysicsStep"/> says about a vessel on rails.</summary>
    public static class PhysicsStepText
    {
        public const string Rails =
            "While the plan's vessel is on rails (get_flight time_warp.on_rails) this step does not start (no step_started, " +
            "timeout_s not counted); it starts once the vessel is off rails. During rails time warp the step fails instead " +
            "(step_failed) and changes nothing: release the warp first (set_time_warp rate 1).";
    }

    /// <summary>
    /// Optional on an <see cref="IStepRun"/>: a step that moves the vessel with engine or RCS thrust. During rails time warp it
    /// fails instead of beginning. Unlike <see cref="IPhysicsStep"/> it does not wait for a vessel on rails.
    /// </summary>
    public interface IThrustStep
    {
    }

    /// <summary>What the description of every <see cref="IThrustStep"/> says about rails time warp.</summary>
    public static class ThrustStepText
    {
        public const string RailsWarp =
            "If the game is in rails time warp when this step is about to start, the step fails (step_failed) and changes " +
            "nothing: release the warp first (set_time_warp rate 1).";
    }

    /// <summary>
    /// Optional on an <see cref="IStepRun"/>: a step that can put the game on rails. While it has, no plan of another vessel is
    /// accepted to start right away.
    /// </summary>
    public interface IRailsStep
    {
        /// <summary>The game is in the rails warp of this step now.</summary>
        bool InRailsWarp { get; }
    }

    /// <summary>
    /// What a step may keep beyond itself in the plan it runs in, and what it may ask about that plan. The hold and end action
    /// methods throw once that plan has ended.
    /// </summary>
    public interface IPlanScope
    {
        /// <summary>The plan's vessel now, readable after the plan has ended; null in tests and once it is destroyed.</summary>
        Vessel Vessel { get; }

        /// <summary>A plan is running on another vessel; waiting plans do not count. False once this plan has ended.</summary>
        bool OtherVesselPlanRunning { get; }

        /// <summary>The hold now in effect; null when there is none.</summary>
        IPlanHold Hold { get; }

        /// <summary>Puts <paramref name="hold"/> in effect; a hold already in effect is released with <paramref name="reason"/>.</summary>
        void SetHold(IPlanHold hold, string reason);

        /// <summary>Releases the hold with <paramref name="reason"/> (event hold_released); false when there is none.</summary>
        bool ReleaseHold(string reason);

        /// <summary>
        /// Calls <paramref name="action"/> with the end reason once when the plan ends, after the hold is released. Only the first
        /// action of a <paramref name="key"/> is kept. An exception is recorded as plan_end_error and never stops the end.
        /// </summary>
        void AtEnd(string key, Action<string> action);
    }

    /// <summary>One key of a plan's abort_on that a guard offers, and its value when the plan leaves it out.</summary>
    public sealed class GuardOption
    {
        public GuardOption(string key, bool defaultOn)
        {
            Key = key;
            Default = defaultOn;
        }

        public string Key { get; }
        public bool Default { get; }
    }

    /// <summary>Why a guard ends the plan.</summary>
    public sealed class GuardTrip
    {
        public GuardTrip(string reason, string detail)
        {
            Reason = reason;
            Detail = detail;
        }

        /// <summary>Plan end reason (plan.end_reason).</summary>
        public string Reason { get; }

        /// <summary>What happened (plan.end_detail).</summary>
        public string Detail { get; }
    }

    /// <summary>The plan a guard made for one plan watches.</summary>
    public interface IGuardedPlan
    {
        int PlanId { get; }

        /// <summary>The plan's vessel; null once it is destroyed.</summary>
        Vessel Vessel { get; }

        /// <summary>Stands for the plan's vessel object: two plans are on the same one when the keys are the same reference.</summary>
        object VesselKey { get; }
    }

    /// <summary>
    /// Watches for trouble while a plan runs, whatever step is running, and ends the plan with its own reason. The Coordinator
    /// asks it every physics frame before it judges the step, and once more before the plan completes. A guard only collects in
    /// game events and reports from Check, so a plan never ends in the middle of the game's own event.
    /// </summary>
    public interface IPlanGuard
    {
        /// <summary>The abort_on keys this guard understands; empty when it is always on.</summary>
        IReadOnlyList<GuardOption> Options { get; }

        /// <summary>The trip of the guard with the lowest number wins when several trip together.</summary>
        int Priority { get; }

        /// <summary>A plan started running; anything seen before belongs to no plan.</summary>
        void Start(int planId);

        /// <summary>
        /// Null when nothing is wrong. <paramref name="enabled"/> tells whether the plan turned a key of <see cref="Options"/> on.
        /// An exception fails the plan's current step.
        /// </summary>
        GuardTrip Check(Func<string, bool> enabled);

        /// <summary>The plan ended; what was seen but not checked yet may still be recorded as events.</summary>
        void Stop();
    }

    public enum StepStatus
    {
        Running,
        Done,
        Failed,
    }

    public sealed class StepResult
    {
        private StepResult(StepStatus status, string message)
        {
            Status = status;
            Message = message;
        }

        public StepStatus Status { get; }
        public string Message { get; }

        public static readonly StepResult Running = new StepResult(StepStatus.Running, null);
        public static readonly StepResult Done = new StepResult(StepStatus.Done, null);
        public static StepResult Failed(string message) => new StepResult(StepStatus.Failed, message);
    }

    /// <summary>What a step sees each frame.</summary>
    public sealed class StepContext
    {
        public StepContext(Dictionary<string, object> parameters) => Parameters = parameters;

        public Dictionary<string, object> Parameters { get; }

        /// <summary>The plan the step belongs to and its place in it (0-based).</summary>
        public int PlanId { get; internal set; }
        public int StepIndex { get; internal set; }

        /// <summary>Game time (UT, seconds) now.</summary>
        public double UT { get; internal set; }

        /// <summary>UT when the step began.</summary>
        public double StartUT { get; internal set; }

        public double Elapsed => UT - StartUT;

        /// <summary>The plan's vessel; null once it is destroyed.</summary>
        public Vessel Vessel { get; internal set; }

        /// <summary>The plan the step runs in: hold and end actions that outlive the step.</summary>
        public IPlanScope Plan { get; internal set; }
    }

    /// <summary>Handler for POST /api/{module}/{op}. Returns the data object; throw BridgeException for expected failures.</summary>
    public delegate object RequestHandler(Dictionary<string, object> args);

    /// <summary>What a module gets at registration.</summary>
    public sealed class ModuleContext
    {
        private readonly Router router;
        private readonly StepRegistry steps;
        private readonly GuardRegistry guards;
        private readonly ICollection<Action> physicsUpdates;

        internal ModuleContext(string moduleName, Router router, StepRegistry steps, Subscriptions subscriptions,
            ICoordinator coordinator, EventLog events, Action<string> log, FlightSession session, GuardRegistry guards = null,
            TranslationStatus translation = null, ICollection<Action> physicsUpdates = null)
        {
            this.physicsUpdates = physicsUpdates ?? new List<Action>();
            Translation = translation ?? new TranslationStatus();
            ModuleName = moduleName;
            this.router = router;
            this.steps = steps;
            this.guards = guards ?? new GuardRegistry();
            Subscriptions = subscriptions;
            Coordinator = coordinator;
            Events = events;
            Log = log;
            Session = session;
        }

        public string ModuleName { get; }

        /// <summary>Register every external subscription here; it is released when the generation stops.</summary>
        public Subscriptions Subscriptions { get; }

        public ICoordinator Coordinator { get; }
        public EventLog Events { get; }
        public Action<string> Log { get; }
        public FlightSession Session { get; }

        /// <summary>Whether a free RCS translation is running; the control module supplies the answer, others only read it.</summary>
        public TranslationStatus Translation { get; }

        public void AddStepType(IStepType stepType) => steps.Add(stepType);

        /// <summary>Calls <paramref name="update"/> every physics frame, after the plans have run.</summary>
        public void AddPhysicsUpdate(Action update) => physicsUpdates.Add(update);

        /// <summary>A guard that keeps nothing per plan: every running plan gets this object.</summary>
        public void AddGuard(IPlanGuard shared) => guards.Add(shared);

        /// <summary>A guard that <paramref name="create"/> makes for each plan when it starts running.</summary>
        public void AddGuard(IReadOnlyList<GuardOption> options, int priority, Func<IGuardedPlan, IPlanGuard> create)
            => guards.Add(options, priority, create);

        public void AddHandler(string op, RequestHandler handler) => router.Add(ModuleName + "/" + op, handler);
    }
}
