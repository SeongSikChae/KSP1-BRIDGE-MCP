using KspBridge.Server.Contracts;
using ModelContextProtocol.Server;
using System.ComponentModel;
using System.Text.Json.Nodes;

[assembly: KspBridgeModule("wait")]

namespace KspBridge.Server.Modules.Wait
{
    /// <summary>Tools of the wait feature (paired with the mod's wait module and its "wait" step type).</summary>
    [McpServerToolType]
    public sealed class WaitTools
    {
        private readonly IBridgeClient bridge;

        public WaitTools(IBridgeClient bridge) => this.bridge = bridge;

        [McpServerTool(Name = "submit_wait")]
        [Description("Submit a one-step plan that holds for the given game seconds (UT, time warp counts) without touching the controls. " +
                     "Same as submit_plan with {\"steps\":[{\"type\":\"wait\",\"params\":{\"seconds\":N}}]}. Needs the flight scene. " +
                     "To wait for the plan to progress or end, call wait_flight_events with since set to the last_seq that " +
                     "get_flight_events returned before you submitted it, and plan_id set to the id in this answer.")]
        public async Task<string> SubmitWait(
            [Description("Game seconds to wait (> 0)")] double seconds,
            [Description("End only the plan running on the active vessel and start this one; plans on other vessels and waiting " +
                         "plans stay")] bool replace = false,
            CancellationToken cancellationToken = default)
            => (await bridge.CallAsync("wait", "submit", new JsonObject { ["seconds"] = seconds, ["replace"] = replace }, cancellationToken)).ToJson();
    }
}
