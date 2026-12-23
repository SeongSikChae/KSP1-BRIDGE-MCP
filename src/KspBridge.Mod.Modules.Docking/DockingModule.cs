using KspBridge.Mod.Core;
using KspBridge.Mod.Modules.Control;

namespace KspBridge.Mod.Modules.Docking
{
    public sealed class DockingModule : IBridgeModule
    {
        public string Name => "docking";

        public void Register(ModuleContext context)
        {
            EventLog events = context.Events;
            context.AddStepType(new ApproachStepType(events,
                step => new GameApproachWorld(ControlStep.RequireVessel(step), events)));
            context.AddStepType(new DockStepType(step => new GameDockWorld(ControlStep.RequireVessel(step))));

            DockedWatch docked = new DockedWatch(context.Coordinator, events, context.Log);
            docked.Subscribe(context.Subscriptions);
            context.AddGuard(docked);
        }
    }
}
