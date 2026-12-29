using KspBridge.Server.Contracts;
using KspBridge.Server.Modules.Flight;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace KspBridge.Server.Tests;

[TestClass]
public sealed class FlightToolsTests
{
    private static JsonElement Element(string json)
    {
        using JsonDocument document = JsonDocument.Parse(json);
        return document.RootElement.Clone();
    }

    [TestMethod]
    public async Task GetFlight_WithoutPartId_SendsNoPartId()
    {
        CapturingBridge bridge = new();

        await new FlightTools(bridge).GetFlight();

        Assert.AreEqual("flight/get", bridge.Route);
        Assert.IsFalse(bridge.Args!.ContainsKey("part_id"));
    }

    [TestMethod]
    public async Task PartId_IsSentAsWritten()
    {
        foreach (string json in new[] { "5", "1.5", "\"abc\"" })
        {
            CapturingBridge bridge = new();

            await new FlightTools(bridge).GetFlight(part_id: Element(json));

            Assert.AreEqual($"{{\"part_id\":{json}}}", bridge.Args!.ToJsonString());
        }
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
