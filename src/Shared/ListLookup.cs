// Shared by the KspBridge.Server.Modules.* list tools as a linked source file.
using KspBridge.Server.Contracts;
using ModelContextProtocol.Protocol;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace KspBridge.Server.Modules
{
    internal sealed record ListItem(string Name, string Description);

    /// <summary>Picks items of a list tool by name. The items live in the server, so it answers without the game.</summary>
    internal static class ListLookup
    {
        /// <param name="names">
        /// The raw argument: binding it as a string list would turn a wrong shape into an SDK error before the tool runs.
        /// </param>
        public static CallToolResult Run(IReadOnlyList<ListItem> items, JsonElement? names)
        {
            if (names is not { } given || given.ValueKind == JsonValueKind.Null)
                return Found(items);
            if (given.ValueKind != JsonValueKind.Array || given.EnumerateArray().Any(n => n.ValueKind != JsonValueKind.String))
                return Rejected("'names' must be a list of strings");

            string[] requested = given.EnumerateArray().Select(n => n.GetString()!).ToArray();
            if (requested.Length == 0)
                return Found(items);

            HashSet<string> known = items.Select(i => i.Name).ToHashSet(StringComparer.Ordinal);
            string[] unknown = requested.Where(n => !known.Contains(n)).Distinct(StringComparer.Ordinal).ToArray();
            if (unknown.Length > 0)
                return Rejected("'names' asks for items that are not in this tool's list: " + string.Join(", ", unknown));

            HashSet<string> wanted = requested.ToHashSet(StringComparer.Ordinal);
            return Found(items.Where(i => wanted.Contains(i.Name)));
        }

        private static CallToolResult Found(IEnumerable<ListItem> items)
            => Result(BridgeResult.Success(new JsonArray(items
                .Select(i => (JsonNode)new JsonObject { ["name"] = i.Name, ["description"] = i.Description })
                .ToArray())));

        private static CallToolResult Rejected(string reason) => Result(BridgeResult.Failure("bad_request", reason));

        private static CallToolResult Result(BridgeResult result) => new()
        {
            IsError = !result.Ok,
            Content = [new TextContentBlock { Text = result.ToJson() }],
        };
    }
}
