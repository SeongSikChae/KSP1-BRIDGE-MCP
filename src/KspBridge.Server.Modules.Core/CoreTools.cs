using KspBridge.Server.Contracts;
using ModelContextProtocol.Server;
using System.ComponentModel;
using System.Text.Json;
using System.Text.Json.Nodes;

[assembly: KspBridgeModule("core")]

namespace KspBridge.Server.Modules.Core
{
    /// <summary>
    /// Planner tools of the core: status, plan submit/get/abort, flight events, step types, and the item lists that explain
    /// plan fields and event types. The plan runs inside KSP (Coordinator); the plan tools only hand it over, read its state or
    /// end it. The item lists are held by this server module and answered without KSP.
    /// </summary>
    [McpServerToolType]
    public sealed class CoreTools
    {
        private readonly IBridgeClient bridge;
        private readonly IServerHostInfo host;

        public CoreTools(IBridgeClient bridge, IServerHostInfo host)
        {
            this.bridge = bridge;
            this.host = host;
        }

        [McpServerTool(Name = "get_status", ReadOnly = true, Idempotent = true)]
        [Description("Bridge and game status: scene, ready (requests may touch the game), versions of server host/modules, mod loader/logic " +
                     "and whether their protocol matches, reload generations, active vessel (name, situation, altitude), " +
                     "plan (the plan running on the active vessel, or, when there is none, the most recently ended plan of this flight; " +
                     "null when there is neither; with its abort_on. Running and waiting plans of all vessels are in get_plan's plans), " +
                     "and the controller (attached, bridge_flybywire_handlers). Call it first and before any scene change; if mod.ok is false the error says why (KSP not running, not loaded, busy).")]
        public async Task<string> GetStatus(CancellationToken cancellationToken)
        {
            BridgeResult mod = await bridge.CallAsync("core", "status", null, cancellationToken);
            // Loader 상태는 Mod가 응답했지만 로직이 없을 때만 묻는다. 연결 자체가 안 되면 다시 물어도 같은 시간만 더 든다.
            BridgeResult loader = mod.Ok || mod.ErrorCode == "mod_unreachable"
                ? BridgeResult.Success(null)
                : await bridge.GetLoaderStatusAsync(cancellationToken);

            JsonObject server = new()
            {
                ["host_version"] = host.HostVersion,
                ["protocol"] = host.ProtocolVersion,
                ["generation"] = host.Generation,
                ["loaded_at"] = host.LoadedAt?.ToString("o"),
                ["modules"] = new JsonArray(host.Modules.Select(m => (JsonNode)JsonValue.Create($"{m.Name} {m.Version}")!).ToArray()),
                ["last_error"] = host.LastError,
            };

            JsonObject result = new() { ["server"] = server };
            if (mod.Ok)
            {
                JsonNode? modProtocol = mod.Data?["versions"]?["protocol"];
                server["protocol_match"] = modProtocol is not null && modProtocol.GetValue<double>() == host.ProtocolVersion;
                result["mod"] = mod.ToNode();
            }
            else
            {
                // 로직이 응답하지 않아도 Loader 상태(모든 규약 버전에서 응답)로 Mod 쪽 버전과 규약 일치 여부를 알린다.
                JsonObject modNode = mod.ToNode();
                JsonNode? loaderProtocol = loader.Ok ? loader.Data?["protocol"] : null;
                server["protocol_match"] = loaderProtocol is null ? null : loaderProtocol.GetValue<double>() == host.ProtocolVersion;
                if (loader.Ok && loader.Data is not null)
                    modNode["loader"] = loader.Data.DeepClone();
                result["mod"] = modNode;
            }
            return result.ToJsonString(BridgeResult.OutputOptions);
        }

        [McpServerTool(Name = "submit_plan", Destructive = false)]
        [Description("Submit a flight plan to the in-game Coordinator. It runs step by step on physics frames even if you are slow or " +
                     "disconnected. plan = {\"steps\":[{\"type\":\"<step type>\",\"params\":{...},\"timeout_s\":<optional>}]," +
                     "\"abort_on\":<optional>,\"part_id\":<optional>,\"start\":<optional {\"separated_from\":<part id>}>}. " +
                     "part_id (a part id from get_parts, an integer 0..4294967295) makes it the plan of the vessel that part belongs " +
                     "to, also after vessels split or join. Without part_id it is the plan of the vessel active now, and when that " +
                     "vessel splits it goes with the side the game keeps as the old vessel. start (only with part_id) makes the plan " +
                     "wait until that part and the separated_from part are in different vessels and the part_id vessel is " +
                     "controllable; without start it starts at once. " +
                     "Step types and their params come from list_step_types. A plan needs the flight scene with ready=true and an " +
                     "active vessel that is not destroyed. A vessel runs one plan at a time; plans of different vessels run together. " +
                     "A plan that starts at once is refused (bad_request) when its vessel already runs a plan, unless replace=true, " +
                     "which ends that plan. A plan that would start at once is also refused, even with replace=true, while another " +
                     "vessel's warp step is on rails warp. A plan that has to wait is accepted, and replace does not end any plan " +
                     "for it. bad_request also when part_id or start.separated_from is not a part of a loaded vessel, both are the " +
                     "same part, start is given without part_id or with a name other than separated_from, or a value is outside " +
                     "these rules. " +
                     "A vessel that has had a plan in this flight stays in physics up to 800 km from the active vessel while it is " +
                     "flying (situation FLYING, SUB_ORBITAL, ORBITING or ESCAPING), also after that plan ended; landed, splashed " +
                     "or on the pad, and for a vessel that never had a plan, the game's default range applies. " +
                     "The answer is the plan summary with the same progress values as get_plan's current. " +
                     "To wait for the plan to progress or end, call wait_flight_events with since set to the last_seq that " +
                     "get_flight_events returned before you submitted the plan, and plan_id set to the id in this answer. " +
                     "list_plan_fields explains the abort_on keys, the plan end reasons and the response fields.")]
        public async Task<string> SubmitPlan(
            [Description("Plan object: {\"steps\":[{\"type\":\"wait\",\"params\":{\"seconds\":5}}]}")] JsonElement plan,
            [Description("End the running plan of this plan's vessel and start this one; used only when the plan starts at once")]
            bool replace = false,
            CancellationToken cancellationToken = default)
        {
            JsonObject args = new() { ["plan"] = JsonNode.Parse(plan.GetRawText()), ["replace"] = replace };
            return (await bridge.CallAsync("core", "plan.submit", args, cancellationToken)).ToJson();
        }

        [McpServerTool(Name = "get_plan", ReadOnly = true, Idempotent = true)]
        [Description("current: the plan running on the active vessel, null when it runs none (even while other vessels run plans). " +
                     "last: the most recently ended plan. plans: every running or waiting plan of all vessels, lowest plan number " +
                     "first, current's plan included; an empty list when there is none. Works in any scene. " +
                     "list_plan_fields explains the response fields, the plan end reasons and the safety-abort keys.")]
        public async Task<string> GetPlan(CancellationToken cancellationToken)
            => (await bridge.CallAsync("core", "plan.get", null, cancellationToken)).ToJson();

        [McpServerTool(Name = "abort_plan", Destructive = true)]
        [Description("End plans now (end_reason=planner_abort): with plan_id only that running or waiting plan, without it every " +
                     "running and waiting plan. The controller releases the vessels of the ended plans. The answer is the summary of " +
                     "one ended plan (the one that was running on the active vessel, else the lowest plan number) and plans, every " +
                     "plan this call ended. bad_request when plan_id is not an integer of 1 or more, when no running or waiting plan " +
                     "has that number, or, without plan_id, when there is no running or waiting plan. " +
                     "list_plan_fields explains the response fields.")]
        public async Task<string> AbortPlan(
            [Description("Why, recorded as end_detail")] string reason = "aborted by planner",
            [Description("Number of the running or waiting plan to end (an integer of 1 or more); omit to end every running and " +
                         "waiting plan")] JsonElement? plan_id = null,
            CancellationToken cancellationToken = default)
        {
            JsonObject args = new() { ["reason"] = reason };
            if (plan_id is JsonElement planIdValue)
                args["plan_id"] = JsonNode.Parse(planIdValue.GetRawText());
            return (await bridge.CallAsync("core", "plan.abort", args, cancellationToken)).ToJson();
        }

        [McpServerTool(Name = "get_flight_events", ReadOnly = true, Idempotent = true)]
        [Description("Flight events after seq 'since', oldest first. The response's last_seq is the last seq of the whole event log. " +
                     "list_event_types explains the event types and event fields.")]
        public async Task<string> GetFlightEvents(
            [Description("Return events with seq greater than this")] long since = 0,
            [Description("Maximum number of events")] int limit = 100,
            CancellationToken cancellationToken = default)
            => (await bridge.CallAsync("core", "events", new JsonObject { ["since"] = since, ["limit"] = limit }, cancellationToken)).ToJson();

        [McpServerTool(Name = "list_step_types", ReadOnly = true, Idempotent = true)]
        [Description("Step types the loaded mod modules provide, with their parameters, for submit_plan.")]
        public async Task<string> ListStepTypes(CancellationToken cancellationToken)
            => (await bridge.CallAsync("core", "step_types", null, cancellationToken)).ToJson();

        [McpServerTool(Name = "list_plan_fields", ReadOnly = true, Idempotent = true)]
        [Description("Returns the plan response fields, plan end reasons and safety-abort keys of get_plan and submit_plan as items " +
                     "with their meanings. Give names to get only those items; omit it, or pass an empty list, to get all of " +
                     "them. Names are case-sensitive: a name that is not in this tool's list is rejected with bad_request. " +
                     "Can be called in any scene, also when KSP is not running. The answer is a list of items, each with name " +
                     "and description.")]
        public ModelContextProtocol.Protocol.CallToolResult ListPlanFields(
            [Description("List of item names to return, as an array of strings, e.g. [\"elapsed_s\"]. Omit to return all items.")]
            JsonElement? names = null)
            => ListLookup.Run(PlanFieldItems.All, names);

        [McpServerTool(Name = "list_event_types", ReadOnly = true, Idempotent = true)]
        [Description("Returns the event types and event fields of get_flight_events as items with their meanings. Give names to " +
                     "get only those items; omit it, or pass an empty list, to get all of them. Names are case-sensitive: " +
                     "a string that is not one of this tool's items is rejected with bad_request. Can be called in any scene, " +
                     "also when KSP is not running. The answer is a list of items, each giving what the item is called and a " +
                     "description of its meaning.")]
        public ModelContextProtocol.Protocol.CallToolResult ListEventTypes(
            [Description("List of item names to return, as an array of strings, e.g. [\"ascend_completed\"]. Omit to return all items.")]
            JsonElement? names = null)
            => ListLookup.Run(EventTypeItems.All, names);
    }
}
