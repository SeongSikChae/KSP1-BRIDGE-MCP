using KspBridge.Server.Contracts;
using ModelContextProtocol.Server;
using System.ComponentModel;
using System.Text.Json.Nodes;

[assembly: KspBridgeModule("measure")]

namespace KspBridge.Server.Modules.Measure
{
    /// <summary>Measurement for game checks (paired with the mod's measure module and its measure_start/measure_stop step types).</summary>
    [McpServerToolType]
    public sealed class MeasureTools
    {
        private readonly IBridgeClient bridge;

        public MeasureTools(IBridgeClient bridge) => this.bridge = bridge;

        [McpServerTool(Name = "measure_start")]
        [Description("Start a measurement: from now the mod records the active vessel's values once per physics frame, independent of " +
                     "MCP call timing, until measure_stop or until it ends by itself. Only one measurement runs at a time (bad_request " +
                     "while one runs); starting a new one drops the previous ended one. Does not change the vessel or a running plan. " +
                     "For frame-exact boundaries use the plan steps measure_start / measure_stop instead. Needs a ready flight scene " +
                     "with an active vessel (not_ready otherwise). Call list_measure_fields for the meanings of the measurement items " +
                     "and response fields.")]
        public async Task<string> MeasureStart(
            [Description("Maximum number of samples, integer 1-180000 (default 30000); one sample per physics frame")] int? sample_limit = null,
            CancellationToken cancellationToken = default)
        {
            JsonObject args = new();
            if (sample_limit.HasValue)
                args["sample_limit"] = sample_limit.Value;
            return (await bridge.CallAsync("measure", "start", args, cancellationToken)).ToJson();
        }

        [McpServerTool(Name = "measure_stop")]
        [Description("End the running measurement with end reason stopped. Returns id, start_ut, end_ut, sample_count and end_reason. " +
                     "bad_request when no measurement is running.")]
        public async Task<string> MeasureStop(CancellationToken cancellationToken = default)
            => (await bridge.CallAsync("measure", "stop", new JsonObject(), cancellationToken)).ToJson();

        [McpServerTool(Name = "get_measurement", ReadOnly = true, Idempotent = true)]
        [Description("The running measurement (samples so far), otherwise the latest ended one; {\"measurement\": null} when there is " +
                     "none. Works in any scene. Pass samples=true to also request the sample list; more than max_samples samples in " +
                     "the range are thinned. Call list_measure_fields for the meanings of the measurement items and response fields.")]
        public async Task<string> GetMeasurement(
            [Description("Range start, elapsed game seconds since start_ut (inclusive; omit for no limit)")] double? from_s = null,
            [Description("Range end, elapsed game seconds since start_ut (inclusive; omit for no limit; must not be below from_s)")] double? to_s = null,
            [Description("Also return the sample list")] bool samples = false,
            [Description("Items of the sample list (default all); t_s and ut are always included")] string[]? items = null,
            [Description("Maximum rows of the sample list, integer 1-2000 (default 200)")] int? max_samples = null,
            CancellationToken cancellationToken = default)
        {
            JsonObject args = new() { ["samples"] = samples };
            if (from_s.HasValue)
                args["from_s"] = from_s.Value;
            if (to_s.HasValue)
                args["to_s"] = to_s.Value;
            if (items is not null)
                args["items"] = new JsonArray(items.Select(i => (JsonNode)JsonValue.Create(i)!).ToArray());
            if (max_samples.HasValue)
                args["max_samples"] = max_samples.Value;
            return (await bridge.CallAsync("measure", "get", args, cancellationToken)).ToJson();
        }

        [McpServerTool(Name = "list_measure_fields", ReadOnly = true, Idempotent = true)]
        [Description("Returns the measured quantities and response fields of measure_start and get_measurement, as items with " +
                     "their meanings. Give names to get only those items; omit it, or pass an empty list, to get all of " +
                     "them. Names are case-sensitive: a name that is not in this tool's list is rejected with bad_request. " +
                     "Can be called in any scene, also when KSP is not running. The answer is a list of items, each with name " +
                     "and description.")]
        public ModelContextProtocol.Protocol.CallToolResult ListMeasureFields(
            [Description("List of item names to return, as an array of strings, e.g. [\"pitch_deg\"]. Omit to return all items.")]
            System.Text.Json.JsonElement? names = null)
            => ListLookup.Run(MeasureFieldItems.All, names);
    }
}
