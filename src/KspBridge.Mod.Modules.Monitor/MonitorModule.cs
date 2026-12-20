using KspBridge.Mod.Core;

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
            context.AddGuard(new MonitorGuard(context.Events, new MonitorReader().Read));
            context.AddGuard(new TouchdownGuard(context.Events, new TouchdownReader().Read));
        }
    }
}
