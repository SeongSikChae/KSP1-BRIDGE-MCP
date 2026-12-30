using KspBridge.Mod.Core;
using KspBridge.Mod.Modules.Control;
using KspBridge.Mod.Modules.Flight;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Warp
{
    /// <summary>Time warp feature: the step type warp and the request warp/set_time_warp.</summary>
    public sealed class WarpModule : IBridgeModule
    {
        private FreeWarpService freeWarp;

        public string Name => "warp";

        public void Register(ModuleContext context)
        {
            PlanRailsBlock planRails = new PlanRailsBlock(context.Coordinator, new GameWarp());
            context.AddStepType(new WarpStepType(context.Events, () => planRails.Blocking));
            context.AddPhysicsUpdate(planRails.Update);

            GameWarp game = new GameWarp();
            FreeControlEntry entry = new FreeControlEntry(
                () => ActiveVesselGate.Require(context, "set_time_warp"),
                () => context.Coordinator.Running);
            freeWarp = new FreeWarpService(entry, game, vessel => game.Vessel = vessel, context.Translation,
                () => Planetarium.GetUniversalTime(), () => planRails.Blocking);
            context.AddHandler("set_time_warp", SetTimeWarp);

            context.AddGuard(new FreeWarpPlanStartGuard(freeWarp.DropPending));
            context.Subscriptions.Add(GameEvents.onGameSceneLoadRequested, _ => freeWarp.DropPending());
            context.Subscriptions.Add(GameEvents.onVesselChange, _ => freeWarp.DropPending());
            context.Subscriptions.Add(freeWarp.DropPending);
        }

        private object SetTimeWarp(Dictionary<string, object> args) => freeWarp.Set(args);
    }
}
