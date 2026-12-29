using KspBridge.Server.Contracts;
using ModelContextProtocol.Server;
using System.ComponentModel;
using System.Text.Json.Nodes;

[assembly: KspBridgeModule("flight")]

namespace KspBridge.Server.Modules.Flight
{
    /// <summary>Flight observation of a vessel (paired with the mod's flight module).</summary>
    [McpServerToolType]
    public sealed class FlightTools
    {
        private readonly IBridgeClient bridge;

        public FlightTools(IBridgeClient bridge) => this.bridge = bridge;

        [McpServerTool(Name = "get_flight", ReadOnly = true, Idempotent = true)]
        [Description("Flight state of a vessel (flight scene only; read-only): the active vessel, or with part_id the vessel that " +
                     "part belongs to, with the same fields. include adds further parts to the answer. " +
                     "list_flight_fields gives the fields of the answer and their meanings. " +
                     "bad_request when part_id is not an integer 0..4294967295 or no loaded vessel has that part. " +
                     "Outside a ready flight scene: not_ready.")]
        public async Task<string> GetFlight(
            [Description("Extra parts: any of stages, resources, body, comm")] string[]? include = null,
            [Description("Read the vessel this part belongs to (a part id from get_parts, an integer 0..4294967295) instead of the " +
                         "active vessel; omit for the active vessel")] System.Text.Json.JsonElement? part_id = null,
            CancellationToken cancellationToken = default)
        {
            JsonObject args = new();
            if (include is not null)
                args["include"] = new JsonArray(include.Select(i => (JsonNode)JsonValue.Create(i)!).ToArray());
            if (part_id is System.Text.Json.JsonElement partIdValue)
                args["part_id"] = JsonNode.Parse(partIdValue.GetRawText());
            return (await bridge.CallAsync("flight", "get", args, cancellationToken)).ToJson();
        }

        [McpServerTool(Name = "list_flight_fields", ReadOnly = true, Idempotent = true)]
        [Description("Returns the response fields of get_flight, including those of the parts added with include, as items with " +
                     "their meanings. Give names to get only those items; omit it, or pass an empty list, to get all of " +
                     "them. The entries of names are case-sensitive: an entry that is not in this tool's list is rejected with " +
                     "bad_request. Can be called in any scene, also when KSP is not running. The answer is a list of items, " +
                     "each giving what the item is called and a description of its meaning.")]
        public ModelContextProtocol.Protocol.CallToolResult ListFlightFields(
            [Description("List of item names to return, as an array of strings, e.g. [\"situation\"]. Omit to return all items.")]
            System.Text.Json.JsonElement? names = null)
            => ListLookup.Run(FlightFieldItems.All, names);
    }
}
