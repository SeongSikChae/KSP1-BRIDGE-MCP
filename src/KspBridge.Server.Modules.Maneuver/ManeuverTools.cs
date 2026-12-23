using KspBridge.Server.Contracts;
using ModelContextProtocol.Protocol;
using ModelContextProtocol.Server;
using System.ComponentModel;
using System.Text.Json;
using System.Text.Json.Nodes;

[assembly: KspBridgeModule("maneuver")]

namespace KspBridge.Server.Modules.Maneuver
{
    /// <summary>
    /// Maneuver nodes (paired with the mod's maneuver module and its execute_node step type). The tools that call the mod pass
    /// the call's arguments on unchanged, so the mod judges unknown parameters and wrong kinds as bad_request; their parameters
    /// are declared only to describe them. list_node_fields answers from the server without calling the mod.
    /// </summary>
    [McpServerToolType]
    public sealed class ManeuverTools
    {
        private const string Readiness =
            "not_ready outside a ready flight scene, without an active vessel, or when maneuver nodes are not usable (the tracking " +
            "station must give orbit prediction and the mission control unlock flight planning; the reason names the facility).";

        private readonly IBridgeClient bridge;

        public ManeuverTools(IBridgeClient bridge) => this.bridge = bridge;

        [McpServerTool(Name = "create_node")]
        [Description("Add a maneuver node to the active vessel after the last node and return it as a node item. Time: exactly one of " +
                     "ut (UT, s), in_s (game seconds from now, > 0) or at (apoapsis / periapsis: the first one after now and after the " +
                     "last node on the reference orbit; one period later when the last node is on it). The node time must be after now " +
                     "and after the last node, and before the reference orbit (the orbit after the last node, or the current orbit) " +
                     "leaves the sphere of influence or enters another body's. With goal.intercept the time given is not the node " +
                     "time but where the search for the node starts. When that start is not after the last node, the new node can " +
                     "be placed right after the last node and then may not be runnable, because the last node's burn can end after " +
                     "the new node's time (a burn starts half its estimated burn_time_s before its node's ut, see get_nodes, and " +
                     "runs past it). So when there is a node, give a start after it that leaves time to finish the last node's " +
                     "burn and to get ready for the new node's burn. Delta-v: components " +
                     "prograde_mps, normal_mps, radial_mps (at least one, not all 0, missing = 0), or goal with exactly one of " +
                     "apoapsis_m (sea level, m: prograde only; not below the node altitude, inside the sphere of influence), " +
                     "periapsis_m (prograde only; 0 up to the node altitude), circular true (circular orbit at the node position, " +
                     "prograde and radial), intercept true or closest. An apoapsis_m, periapsis_m or circular goal is met on the " +
                     "game's orbit after the node within 1 m. intercept and closest are worked out from the target, which must be a " +
                     "vessel or a docking port: set it first with set_target. intercept: a node with prograde delta-v only, after " +
                     "which the next closest approach to the target is within 10 km; rejected when the two orbit planes differ by " +
                     "more than 1°. Its node is searched from the start time as far as the synodic period of the two orbits, ten " +
                     "periods of the reference orbit at most. closest: a node at the given time that brings the next closest " +
                     "approach to closest.distance_m (m, >= 0, default 100). Of the nodes either goal finds that stay above the " +
                     "atmosphere or terrain until that approach, it takes the one with the least delta-v; the remaining fuel is not " +
                     "checked. After creating the node, confirm it with get_target's closest. Hohmann transfer: create_node at " +
                     "periapsis with goal.apoapsis_m, then create_node at apoapsis with goal.circular true; run them with a plan " +
                     "warp (to node, lead_s 60) → execute_node → warp (to node, lead_s 60) → execute_node. bad_request (no node " +
                     "is added) while a plan runs, when landed, splashed or on the pad, for an apoapsis / periapsis the reference orbit does not have, " +
                     "a goal it cannot reach, when the game computes no orbit after the node, or for arguments outside these rules or " +
                     "unknown ones; for intercept and closest also without a target, with a body as the target, a target in another " +
                     "sphere of influence or on the surface, an open reference orbit, or when no such node is found. " + Readiness +
                     " For the fields of a node item and their meanings, call list_node_fields.")]
        public async Task<string> CreateNode(
            RequestContext<CallToolRequestParams> context,
            [Description("Node time, UT (s)")] JsonElement? ut = null,
            [Description("Node time, game seconds from now (number > 0)")] JsonElement? in_s = null,
            [Description("Node time: \"apoapsis\" or \"periapsis\"")] JsonElement? at = null,
            [Description("Delta-v along the velocity (m/s, number)")] JsonElement? prograde_mps = null,
            [Description("Delta-v along the orbit normal, position × velocity (m/s, number)")] JsonElement? normal_mps = null,
            [Description("Delta-v in the orbit plane away from the body (m/s, number)")] JsonElement? radial_mps = null,
            [Description("Goal object with exactly one of apoapsis_m (number), periapsis_m (number), circular (true), intercept (true) " +
                         "or closest (object with distance_m, number >= 0, default 100); intercept and closest need set_target first")]
            JsonElement? goal = null,
            CancellationToken cancellationToken = default)
            => (await bridge.CallAsync("maneuver", "create", Raw(context), cancellationToken)).ToJson();

        [McpServerTool(Name = "get_nodes", ReadOnly = true, Idempotent = true)]
        [Description("The active vessel's maneuver nodes in UT order, as node items in the list nodes; an empty list without nodes. " +
                     "Does not change anything; works while a plan runs. " + Readiness + " For the response fields and their " +
                     "meanings, call list_node_fields.")]
        public async Task<string> GetNodes(RequestContext<CallToolRequestParams> context, CancellationToken cancellationToken = default)
            => (await bridge.CallAsync("maneuver", "get", Raw(context), cancellationToken)).ToJson();

        [McpServerTool(Name = "delete_node")]
        [Description("Remove a maneuver node by index (the nodes after it move up one number) or every node with all true, and return " +
                     "the list as get_nodes does. all with no node is not an error. bad_request (nothing removed) for a number that is " +
                     "not there, both or neither of index and all, all not true, unknown arguments, or while a plan runs. " + Readiness)]
        public async Task<string> DeleteNode(
            RequestContext<CallToolRequestParams> context,
            [Description("Node number (integer >= 0, UT order)")] JsonElement? index = null,
            [Description("true to remove every node")] JsonElement? all = null,
            CancellationToken cancellationToken = default)
            => (await bridge.CallAsync("maneuver", "delete", Raw(context), cancellationToken)).ToJson();

        [McpServerTool(Name = "list_node_fields", ReadOnly = true, Idempotent = true)]
        [Description("Returns the node response fields of create_node and get_nodes as items with their meanings. Give names to get " +
                     "only those items; omit it, or pass an empty list, to get all of them. Names are case-sensitive: a " +
                     "name that is not in this tool's list is rejected with bad_request. Can be called in any scene, also " +
                     "when KSP is not running. The answer is a list of items, each with name and description.")]
        public CallToolResult ListNodeFields(
            [Description("List of item names to return, as an array of strings, e.g. [\"burn_time_s\"]. Omit to return all items.")]
            JsonElement? names = null)
            => ListLookup.Run(NodeFieldItems.All, names);

        /// <summary>The call's arguments as they came.</summary>
        private static JsonObject Raw(RequestContext<CallToolRequestParams> context)
        {
            JsonObject args = new();
            if (context.Params?.Arguments is { } arguments)
            {
                foreach (KeyValuePair<string, JsonElement> pair in arguments)
                    args[pair.Key] = JsonNode.Parse(pair.Value.GetRawText());
            }
            return args;
        }
    }
}
