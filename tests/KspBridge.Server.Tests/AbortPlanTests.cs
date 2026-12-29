using KspBridge.Server.Contracts;
using KspBridge.Server.Modules.Core;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace KspBridge.Server.Tests;

[TestClass]
public sealed class AbortPlanTests
{
    private static JsonElement Element(string json)
    {
        using JsonDocument document = JsonDocument.Parse(json);
        return document.RootElement.Clone();
    }

    // The host information is used by get_status only.
    private static CoreTools Tools(IBridgeClient bridge) => new(bridge, null!);

    [TestMethod]
    public async Task AbortPlan_WithoutPlanId_SendsNoPlanId()
    {
        CapturingBridge bridge = new();

        await Tools(bridge).AbortPlan();

        Assert.AreEqual("core/plan.abort", bridge.Route);
        Assert.AreEqual("{\"reason\":\"aborted by planner\"}", bridge.Args!.ToJsonString());
    }

    [TestMethod]
    [DataRow("3")]
    [DataRow("1.5")]
    [DataRow("\"abc\"")]
    [DataRow("true")]
    public async Task AbortPlan_PlanId_GoesToModAsItWas(string planId)
    {
        CapturingBridge bridge = new();

        await Tools(bridge).AbortPlan(plan_id: Element(planId));

        Assert.AreEqual(planId, bridge.Args!["plan_id"]!.ToJsonString());
    }

    private sealed class CapturingBridge : IBridgeClient
    {
        public string? Route { get; private set; }
        public JsonObject? Args { get; private set; }

        public Task<BridgeResult> CallAsync(string module, string op, JsonNode? args = null, CancellationToken cancellationToken = default)
        {
            Route = module + "/" + op;
            Args = args?.AsObject();
            return Task.FromResult(BridgeResult.Success(new JsonObject()));
        }

        public Task<BridgeResult> GetLoaderStatusAsync(CancellationToken cancellationToken = default) => throw new NotSupportedException();

        public Task<BridgeResult> ReloadModAsync(CancellationToken cancellationToken = default) => throw new NotSupportedException();
    }
}
