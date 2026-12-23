using KspBridge.Mod.Core;
using KspBridge.Mod.Modules.Flight;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Target
{
    /// <summary>
    /// Targets of the active vessel: target/list answers every other vessel of the game, nearest first, with the docking ports
    /// of the loaded ones; target/set and target/clear change the game's target; target/get reads it. list changes nothing; get
    /// and set can make the game recompute the flight plan.
    /// </summary>
    public sealed class TargetModule : IBridgeModule
    {
        private ModuleContext context;

        public string Name => "target";

        public void Register(ModuleContext moduleContext)
        {
            context = moduleContext;
            context.AddHandler("list", List);
            context.AddHandler("set", Set);
            context.AddHandler("clear", Clear);
            context.AddHandler("get", Get);
        }

        private object List(Dictionary<string, object> args)
        {
            Vessel active = ActiveVesselGate.Require(context, "list_targets");
            return TargetCandidates.Build(new GameTargetWorld(active));
        }

        private object Set(Dictionary<string, object> args) => Commands("set_target").Set(args);

        private object Clear(Dictionary<string, object> args) => Commands("clear_target").Clear();

        private object Get(Dictionary<string, object> args) => Commands("get_target").Get();

        /// <summary>The commands on the game as it is now; not_ready when the flight scene cannot be read.</summary>
        private TargetCommands Commands(string tool)
        {
            Vessel active = ActiveVesselGate.Require(context, tool);
            return new TargetCommands(new GameTargetWorld(active), context.Coordinator.Running);
        }
    }
}
