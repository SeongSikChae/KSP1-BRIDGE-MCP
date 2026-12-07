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
                     "and whether their protocol matches, reload generations, active vessel (name, situation, altitude), the current plan " +
                     "(null when no plan belongs to this flight; with its abort_on), and the controller (attached, " +
                     "bridge_flybywire_handlers). Call it first and before any scene change; if mod.ok is false the error says why (KSP not running, not loaded, busy).")]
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
                     "\"abort_on\":<optional>}. " +
                     "Step types and their params come from list_step_types. A plan needs the flight scene with ready=true and an " +
                     "active vessel that is not destroyed. The plan ends by itself when the vessel is destroyed (vessel_destroyed, always on) and, unless " +
                     "abort_on={\"part_loss\":false}, when it loses a part by an explosion or a broken joint (part_loss; staging is no " +
                     "loss). abort_on={\"no_thrust\":true} also ends it when the throttle is up and every engine that ran is out " +
                     "(no_thrust; off by default so a plan can wait for burnout and stage). " +
                     "If a plan is running, set replace=true to end it (end_reason=planner_abort) and start this one. " +
                     "The answer is the plan summary with the same progress values as get_plan's current. " +
                     "Follow progress with get_plan / get_flight_events.")]
        public async Task<string> SubmitPlan(
            [Description("Plan object: {\"steps\":[{\"type\":\"wait\",\"params\":{\"seconds\":5}}]}")] JsonElement plan,
            [Description("End a running plan and start this one")] bool replace = false,
            CancellationToken cancellationToken = default)
        {
            JsonObject args = new() { ["plan"] = JsonNode.Parse(plan.GetRawText()), ["replace"] = replace };
            return (await bridge.CallAsync("core", "plan.submit", args, cancellationToken)).ToJson();
        }

        [McpServerTool(Name = "get_plan", ReadOnly = true, Idempotent = true)]
        [Description("The running plan (current) and the last ended plan (last) with every step's state, end_reason " +
                     "(completed, planner_abort, step_failed, timeout, reload, vessel_change, scene_change, new_flight, " +
                     "vessel_destroyed, part_loss, no_thrust) and end_detail, and abort_on (which safety aborts the plan has on). " +
                     "current also has progress values in game seconds: elapsed_s (since submit), step_elapsed_s, " +
                     "step_timeout_remaining_s (null without timeout_s), step_progress (what the step reports, e.g. wait: target_s, " +
                     "remaining_s; null when the step reports nothing) and step_progress_error. Step values are null until the current " +
                     "step begins (right after submit and between steps). current.hold is what the plan keeps holding across steps " +
                     "(e.g. {type: attitude, target}; null when nothing is held) and hold_error why it could not be read. " +
                     "Works in any scene and never fails.")]
        public async Task<string> GetPlan(CancellationToken cancellationToken)
            => (await bridge.CallAsync("core", "plan.get", null, cancellationToken)).ToJson();

        [McpServerTool(Name = "abort_plan", Destructive = true)]
        [Description("End the running plan now (end_reason=planner_abort). The controller releases the vessel.")]
        public async Task<string> AbortPlan(
            [Description("Why, recorded as end_detail")] string reason = "aborted by planner",
            CancellationToken cancellationToken = default)
            => (await bridge.CallAsync("core", "plan.abort", new JsonObject { ["reason"] = reason }, cancellationToken)).ToJson();

        [McpServerTool(Name = "get_flight_events", ReadOnly = true, Idempotent = true)]
        [Description("Flight events after seq 'since' (plan_submitted, step_started, step_completed, plan_completed, plan_aborted, " +
                     "hold_released, plan_end_error, plan_guard_error, logic_started, from control steps throttle_cut, stage_activated, " +
                     "action_group_changed, from wait_until condition_met (every condition with its value), from warp warp_completed " +
                     "(target_ut, ut, error_s, max_rails_rate, max_physics_rate, real_s, blocked) and warp_released (reason, rate: the " +
                     "plan ended while warping and the rate went to 1), from ascend and circularize ascend_completed (apoapsis_m, " +
                     "periapsis_m, inclination_deg, altitude_m, max_q_kpa, max_aoa_deg, stages, max_aoa_ut, max_aoa_altitude_m, " +
                     "max_aoa_q_kpa, max_aoa_limit_deg: the UT, sea level altitude and dynamic pressure of the frame with the largest " +
                     "angle of attack and the angle of attack limit on that frame, null when it had no limit or no frame counted the " +
                     "angle of attack; max_aoa_excess_deg (the largest angle of attack minus the angle of attack limit over the frames " +
                     "that have both, so it can be 0 or less; 0 or less means the angle of attack was never over the limit), " +
                     "max_aoa_excess_ut, max_aoa_excess_q_kpa: the UT and dynamic pressure of the frame the max_aoa_excess_deg value " +
                     "came from), circularize_completed (apoapsis_m, " +
                     "periapsis_m, eccentricity, inclination_deg, remaining_dv_mps, burn_start_ut, ut, stages), from execute_node " +
                     "node_executed (node_ut, node_dv_mps, burn_time_s, burn_start_ut, ut, stages, remaining_dv_mps and its " +
                     "prograde/normal/radial parts, planned and actual apoapsis_m, periapsis_m, inclination_deg, actual eccentricity) " +
                     "and stage_activated with " +
                     "reason boosters_out or no_running_engine for automatic staging, and parts_lost (count and " +
                     "parts: name, kind exploded/broke_off, cause crash, collision, crash_splashdown, overheat, over_g, over_pressure " +
                     "or null) whenever the vessel loses parts while a plan runs), oldest first. " +
                     "Pass the returned last_seq as 'since' next time to read only new events.")]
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
