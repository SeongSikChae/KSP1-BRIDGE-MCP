using KspBridge.Server.Contracts;
using ModelContextProtocol.Protocol;
using ModelContextProtocol.Server;
using System.ComponentModel;
using System.Text.Json;
using System.Text.Json.Nodes;

[assembly: KspBridgeModule("target")]

namespace KspBridge.Server.Modules.Target
{
    /// <summary>Targets of the active vessel (paired with the mod's target module).</summary>
    [McpServerToolType]
    public sealed class TargetTools
    {
        private const string Readiness =
            "not_ready outside the flight scene, while a scene is loading, before the flight scene is ready, or without an active " +
            "vessel.";

        private const string FlightPlanEffect =
            "When no plan is running, there is a maneuver node and the target is a vessel or a docking port, this makes the game " +
            "recompute its flight plan from the vessel's current orbit, so the orbit after a node that get_nodes shows can change " +
            "afterwards. ";

        private readonly IBridgeClient bridge;

        public TargetTools(IBridgeClient bridge) => this.bridge = bridge;

        [McpServerTool(Name = "list_targets", ReadOnly = true, Idempotent = true)]
        [Description("Lists what can be targeted from the active vessel: every other vessel, nearest first, with the docking ports " +
                     "of the loaded ones (flight scene only; read-only). Takes no arguments. Answers {vessels}: a list of vessel " +
                     "items, each loaded one with its list of docking ports; an empty list when there is no other vessel. " + Readiness)]
        public async Task<string> ListTargets(CancellationToken cancellationToken = default)
            => (await bridge.CallAsync("target", "list", new JsonObject(), cancellationToken)).ToJson();

        [McpServerTool(Name = "set_target", Destructive = false)]
        [Description("Sets the game's target of the active vessel to another vessel, to a docking port or to a celestial body (flight " +
                     "scene only). Give exactly one of: vessel_id (any other vessel, loaded or not); part_id together with " +
                     "module_index (a docking port of a loaded vessel, not of the active one, within 200 m); body (the name of a " +
                     "celestial body, case-sensitive). list_targets gives the vessel ids, part ids and module numbers. Cannot be " +
                     "used while a plan runs. Answers the new target and its values relative to the active vessel as one group. " +
                     FlightPlanEffect +
                     "bad_request, with the target unchanged, while a plan runs, for arguments outside these rules or unknown " +
                     "ones, or when what is named cannot be targeted: it does not exist, is the active vessel or a part of it, is " +
                     "a part of a vessel that is not loaded, the module is not a docking port, the port is too far, or the body is " +
                     "the one being orbited or one that body orbits (the root body of the system can be targeted). " + Readiness)]
        public async Task<string> SetTarget(
            RequestContext<CallToolRequestParams> context,
            [Description("Vessel id to target (integer 0 to 4294967295)")] JsonElement? vessel_id = null,
            [Description("Part id of the docking port to target (integer 0 to 4294967295), with module_index")]
            JsonElement? part_id = null,
            [Description("Module number of the docking port (integer >= 0), with part_id")] JsonElement? module_index = null,
            [Description("Name of the celestial body to target, e.g. \"Mun\"")] JsonElement? body = null,
            CancellationToken cancellationToken = default)
            => (await bridge.CallAsync("target", "set", Arguments(context), cancellationToken)).ToJson();

        [McpServerTool(Name = "clear_target", Destructive = false)]
        [Description("Removes the game's target of the active vessel (flight scene only). Takes no arguments; having no target is " +
                     "not an error. Answers the target and its relative values as one group, all null after clearing. " +
                     "bad_request, with the target unchanged, while a plan runs. " + Readiness)]
        public async Task<string> ClearTarget(CancellationToken cancellationToken = default)
            => (await bridge.CallAsync("target", "clear", new JsonObject(), cancellationToken)).ToJson();

        [McpServerTool(Name = "get_target", Destructive = false)]
        [Description("The active vessel's target and its values relative to the active vessel (flight scene only), also a target the " +
                     "player chose in the game. Takes no arguments; does not change the target; works while a plan runs. Answers " +
                     "one group: the target, its relative values and the next closest approach (closest, or closest_unavailable " +
                     "with why there is none), all null when there is no target. The closest approach is the one found within one " +
                     "period of the reference orbit: the orbit after the last maneuver node, or the current orbit without nodes. " +
                     FlightPlanEffect + Readiness)]
        public async Task<string> GetTarget(CancellationToken cancellationToken = default)
            => (await bridge.CallAsync("target", "get", new JsonObject(), cancellationToken)).ToJson();

        /// <summary>Every argument of the call, also unknown ones and nulls, so that the mod judges them.</summary>
        private static JsonObject Arguments(RequestContext<CallToolRequestParams> context)
        {
            JsonObject args = new();
            if (context.Params?.Arguments is { } arguments)
            {
                foreach (KeyValuePair<string, JsonElement> pair in arguments)
                    args[pair.Key] = BridgeArguments.FromElement(pair.Value);
            }
            return args;
        }
    }
}
