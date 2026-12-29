using KspBridge.Mod.Core;
using System;

namespace KspBridge.Mod.Modules.Monitor
{
    /// <summary>
    /// Monitor feature: the plan guard that records overheating, tumbling and flipping as events and ends the plan on them when the
    /// plan asks for it, and the plan guard that records the touchdown of a vessel that was airborne.
    /// </summary>
    public sealed class MonitorModule : IBridgeModule
    {
        public string Name => "monitor";

        public void Register(ModuleContext context)
        {
            context.AddGuard(MonitorGuard.Keys, 0, MonitorGuards(context.Events, new MonitorReader().Read));
            context.AddGuard(TouchdownGuard.NoOptions, 0, TouchdownGuards(context.Events, new TouchdownReader().Read));
        }

        internal static Func<IGuardedPlan, IPlanGuard> MonitorGuards(EventLog events, Func<Vessel, MonitorFrame> read)
            => plan => new MonitorGuard(events, () => read(plan.Vessel));

        internal static Func<IGuardedPlan, IPlanGuard> TouchdownGuards(EventLog events, Func<Vessel, TouchdownFrame> read)
            => plan => new TouchdownGuard(events, () => read(plan.Vessel));
    }
}
