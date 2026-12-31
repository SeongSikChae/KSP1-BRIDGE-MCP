using KspBridge.Mod.Core;
using KspBridge.Mod.Modules.Flight;
using System;
using System.Collections.Generic;
using UnityEngine;

namespace KspBridge.Mod.Modules.Tower
{
    /// <summary>
    /// The catch towers of the space center: tower/create builds both, tower/delete removes both, tower/get reads them,
    /// tower/catch prepares a part for one of them to catch and tower/release lets go. Leaving or reloading the flight scene
    /// and stopping the logic generation remove them.
    /// </summary>
    public sealed class TowerModule : IBridgeModule
    {
        private ModuleContext context;
        private TowerCommands commands;

        public string Name => "tower";

        public void Register(ModuleContext moduleContext)
        {
            context = moduleContext;
            commands = new TowerCommands(new GameTowerWorld(), context.Events, context.Log);
            context.Subscriptions.Add(GameEvents.onGameSceneLoadRequested, _ => commands.RemoveAll());
            context.Subscriptions.Add(GameEvents.onVesselGoOffRails, vessel => commands.OnVesselOffRails(vessel.persistentId));
            context.Subscriptions.Add(commands.RemoveAll);
            context.AddPhysicsUpdate(() => commands.PhysicsUpdate(Time.fixedDeltaTime));
            Handle("create", "create_tower", _ => commands.Create());
            Handle("delete", "delete_tower", _ => commands.Delete());
            Handle("get", "get_tower", _ => commands.Get());
            Handle("catch", "catch_vessel", commands.Catch);
            Handle("release", "release_vessel", commands.Release);
        }

        /// <summary>Answers not_ready, naming <paramref name="tool"/>, when the flight scene cannot be read.</summary>
        private void Handle(string op, string tool, Func<Dictionary<string, object>, Dictionary<string, object>> command)
            => context.AddHandler(op, args =>
            {
                ActiveVesselGate.Require(context, tool);
                return command(args);
            });
    }
}
