using KspBridge.Server.Contracts;
using KspBridge.Server.Modules.Control;
using KspBridge.Server.Modules.Warp;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace KspBridge.Server.Tests;

[TestClass]
public sealed class FreeControlToolsTests
{
    private static JsonElement Element(string json)
    {
        using JsonDocument document = JsonDocument.Parse(json);
        return document.RootElement.Clone();
    }

    [TestMethod]
    public async Task SetTimeWarp_RateBeyondDoubleRange_GoesToModAsString()
    {
        CapturingBridge bridge = new();

        await new WarpTools(bridge).SetTimeWarp(rate: Element("1e400"), mode: Element("\"rails\""));

        Assert.AreEqual("warp", bridge.Module);
        Assert.AreEqual("set_time_warp", bridge.Op);
        Assert.AreEqual(JsonValueKind.String, bridge.Args!["rate"]!.GetValueKind());
        Assert.AreEqual("1e400", bridge.Args["rate"]!.GetValue<string>());
        Assert.AreEqual("rails", bridge.Args["mode"]!.GetValue<string>());
    }

    [TestMethod]
    public async Task SetTimeWarp_NegativeRateBeyondDoubleRange_GoesToModAsString()
    {
        CapturingBridge bridge = new();

        await new WarpTools(bridge).SetTimeWarp(rate: Element("-1e400"));

        Assert.AreEqual("-1e400", bridge.Args!["rate"]!.GetValue<string>());
        Assert.IsFalse(bridge.Args.ContainsKey("mode"));
    }

    [TestMethod]
    public async Task SetTimeWarp_OrdinaryValues_GoToModAsTheyWere()
    {
        CapturingBridge bridge = new();

        await new WarpTools(bridge).SetTimeWarp(rate: Element("50"), mode: Element("\"physics\""));

        Assert.AreEqual("{\"rate\":50,\"mode\":\"physics\"}", bridge.Args!.ToJsonString());
    }

    [TestMethod]
    public async Task SetTimeWarp_RateThatReadsAsZeroDouble_GoesToModAsNumber()
    {
        CapturingBridge bridge = new();

        await new WarpTools(bridge).SetTimeWarp(rate: Element("1e-400"));

        Assert.AreEqual(JsonValueKind.Number, bridge.Args!["rate"]!.GetValueKind());
        Assert.AreEqual("1e-400", bridge.Args["rate"]!.ToJsonString());
    }

    [TestMethod]
    public async Task SetTimeWarp_NullStringAndBooleanRate_GoToModAsTheyWere()
    {
        foreach (string json in new[] { "null", "\"fast\"", "true" })
        {
            CapturingBridge bridge = new();

            await new WarpTools(bridge).SetTimeWarp(rate: Element(json));

            Assert.AreEqual($"{{\"rate\":{json}}}", bridge.Args!.ToJsonString());
        }
    }

    [TestMethod]
    public async Task SetRcs_TranslationAxesAndDurationBeyondDoubleRange_GoToModAsStrings()
    {
        CapturingBridge bridge = new();

        await new ControlTools(bridge).SetRcs(
            state: Element("\"on\""),
            translation: Element("{\"x\":1e400,\"y\":-1e400,\"z\":0.5,\"duration_s\":1e999}"));

        Assert.AreEqual("control", bridge.Module);
        Assert.AreEqual("set_rcs", bridge.Op);
        Assert.AreEqual("on", bridge.Args!["state"]!.GetValue<string>());
        JsonObject translation = bridge.Args["translation"]!.AsObject();
        Assert.AreEqual("1e400", translation["x"]!.GetValue<string>());
        Assert.AreEqual("-1e400", translation["y"]!.GetValue<string>());
        Assert.AreEqual(JsonValueKind.Number, translation["z"]!.GetValueKind());
        Assert.AreEqual("0.5", translation["z"]!.ToJsonString());
        Assert.AreEqual("1e999", translation["duration_s"]!.GetValue<string>());
    }

    [TestMethod]
    public async Task SetRcs_TranslationWithRepeatedKey_ReachesBridgeWithOrderAndRepeat()
    {
        CapturingBridge bridge = new();

        await new ControlTools(bridge).SetRcs(translation: Element("{\"x\":1,\"x\":0.5,\"duration_s\":1}"));

        Assert.AreEqual("{\"translation\":{\"x\":1,\"x\":0.5,\"duration_s\":1}}", bridge.Args!.ToJsonString());
    }

    [TestMethod]
    public async Task SetRcs_TranslationWithRepeatedKeyAndNumberBeyondDoubleRange_ReachesBridgeWithThatNumberAsString()
    {
        CapturingBridge bridge = new();

        await new ControlTools(bridge).SetRcs(translation: Element("{\"x\":1e400,\"x\":0.5,\"duration_s\":1}"));

        Assert.AreEqual("{\"translation\":{\"x\":\"1e400\",\"x\":0.5,\"duration_s\":1}}", bridge.Args!.ToJsonString());
    }

    [TestMethod]
    public async Task SetRcs_OrdinaryValues_GoToModAsTheyWere()
    {
        CapturingBridge bridge = new();

        await new ControlTools(bridge).SetRcs(
            translation: Element("{\"x\":1,\"z\":-0.5,\"duration_s\":2.5,\"y\":1e-400}"),
            stop_translation: Element("false"));

        Assert.AreEqual("{\"translation\":{\"x\":1,\"z\":-0.5,\"duration_s\":2.5,\"y\":1e-400},\"stop_translation\":false}", bridge.Args!.ToJsonString());
    }

    [TestMethod]
    public async Task SetRcs_NullTranslationAndStringStopTranslation_GoToModAsTheyWere()
    {
        CapturingBridge bridge = new();

        await new ControlTools(bridge).SetRcs(translation: Element("null"), stop_translation: Element("\"yes\""));

        Assert.AreEqual("{\"translation\":null,\"stop_translation\":\"yes\"}", bridge.Args!.ToJsonString());
    }

    [TestMethod]
    public async Task SetSas_StateBeyondDoubleRange_GoesToModAsString()
    {
        CapturingBridge bridge = new();

        await new ControlTools(bridge).SetSas(state: Element("1e400"));

        Assert.AreEqual("control", bridge.Module);
        Assert.AreEqual("set_sas", bridge.Op);
        Assert.AreEqual(JsonValueKind.String, bridge.Args!["state"]!.GetValueKind());
        Assert.AreEqual("1e400", bridge.Args["state"]!.GetValue<string>());
    }

    [TestMethod]
    public async Task SetSas_OrdinaryValues_GoToModAsTheyWere()
    {
        CapturingBridge bridge = new();

        await new ControlTools(bridge).SetSas(state: Element("\"on\""), mode: Element("\"prograde\""));

        Assert.AreEqual("{\"state\":\"on\",\"mode\":\"prograde\"}", bridge.Args!.ToJsonString());
    }

    private sealed class CapturingBridge : IBridgeClient
    {
        public string? Module { get; private set; }
        public string? Op { get; private set; }
        public JsonObject? Args { get; private set; }

        public Task<BridgeResult> CallAsync(string module, string op, JsonNode? args = null, CancellationToken cancellationToken = default)
        {
            Module = module;
            Op = op;
            Args = args?.AsObject();
            return Task.FromResult(BridgeResult.Success(new JsonObject()));
        }

        public Task<BridgeResult> GetLoaderStatusAsync(CancellationToken cancellationToken = default) => throw new NotSupportedException();

        public Task<BridgeResult> ReloadModAsync(CancellationToken cancellationToken = default) => throw new NotSupportedException();
    }
}
