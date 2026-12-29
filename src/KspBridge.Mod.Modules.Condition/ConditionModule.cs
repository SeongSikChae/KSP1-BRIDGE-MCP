using KspBridge.Mod.Core;
using System;

namespace KspBridge.Mod.Modules.Condition
{
    /// <summary>Condition feature: the step type wait_until and the plan guards that end a plan on losses or without thrust.</summary>
    public sealed class ConditionModule : IBridgeModule
    {
        public string Name => "condition";

        public void Register(ModuleContext context)
        {
            context.AddStepType(new WaitUntilStepType(context.Events));
            LossEvents losses = new LossEvents();
            losses.Subscribe(context.Subscriptions);
            context.AddGuard(LossGuard.Keys, 0, LossGuards(losses, context.Events));
            context.AddGuard(NoThrustGuard.Keys, 1, NoThrustGuards(ReadEngines));
        }

        internal static Func<IGuardedPlan, IPlanGuard> LossGuards(LossEvents source, EventLog events)
            => plan => new LossGuard(source, events, () => plan.Vessel);

        internal static Func<IGuardedPlan, IPlanGuard> NoThrustGuards(Func<Vessel, EngineState?> read)
            => plan => new NoThrustGuard(() => plan.Vessel, read);

        internal static EngineState? ReadEngines(Vessel vessel) => vessel == null ? (EngineState?)null : EngineReader.Read(vessel);
    }
}
