using KspBridge.Server.Modules;
using KspBridge.Server.Modules.Core;
using KspBridge.Shared;
using Microsoft.AspNetCore.Builder;
using Microsoft.Extensions.DependencyInjection;
using ModelContextProtocol;
using ModelContextProtocol.Client;
using ModelContextProtocol.Protocol;
using System.Net;
using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace KspBridge.Server.Tests;

[TestClass]
public sealed class WaitFlightEventsEndpointTests
{
    private string root = null!;

    [TestInitialize]
    public void Init() => root = TestServers.NewTempDir();

    [TestCleanup]
    public void Cleanup()
    {
        try { Directory.Delete(root, recursive: true); } catch (IOException) { } catch (UnauthorizedAccessException) { }
    }

    [TestMethod]
    public async Task SinceMissingOrNull_BadRequestThroughMcp()
    {
        using FakeMod mod = new();
        await using WebApplication app = await StartWithCoreModuleAsync(mod.Url, "server");
        await using McpClient client = await ConnectAsync(app);

        JsonObject omitted = await CallAsync(client, []);
        JsonObject nullValue = await CallAsync(client, new() { ["since"] = null });

        foreach (JsonObject json in new[] { omitted, nullValue })
        {
            Assert.IsFalse(json["ok"]!.GetValue<bool>(), json.ToJsonString());
            Assert.AreEqual("bad_request", json["error"]!["code"]!.GetValue<string>());
            Assert.IsFalse(json.ContainsKey("data"));
        }
        Assert.AreEqual(0, mod.RequestCount);
    }

    [TestMethod]
    public async Task ToolList_MarksWaitFlightEventsReadOnly()
    {
        using FakeMod mod = new();
        await using WebApplication app = await StartWithCoreModuleAsync(mod.Url, "server");
        await using McpClient client = await ConnectAsync(app);

        McpClientTool tool = (await client.ListToolsAsync()).Single(t => t.Name == "wait_flight_events");

        Assert.IsTrue(tool.ProtocolTool.Annotations?.ReadOnlyHint);
    }

    [TestMethod]
    public async Task FailureAnswers_DoNotSetIsError()
    {
        using FakeMod mod = new();
        await using WebApplication reachable = await StartWithCoreModuleAsync(mod.Url, "reachable");
        await using McpClient client = await ConnectAsync(reachable);
        await using WebApplication unreachable = await StartWithCoreModuleAsync($"http://127.0.0.1:{TestServers.FreePort()}", "unreachable");
        await using McpClient clientWithoutMod = await ConnectAsync(unreachable);

        (CallToolResult badRequest, JsonObject badRequestJson) = await CallWithResultAsync(client, []);
        (CallToolResult timeout, JsonObject timeoutJson) = await CallWithResultAsync(client, new() { ["since"] = 0, ["timeout_s"] = 0.5 });
        (CallToolResult unreachableResult, JsonObject unreachableJson) = await CallWithResultAsync(clientWithoutMod, new() { ["since"] = 0 });

        AssertFailureWithoutIsError(badRequest, badRequestJson, "bad_request");
        AssertFailureWithoutIsError(timeout, timeoutJson, "timeout");
        AssertFailureWithoutIsError(unreachableResult, unreachableJson, "mod_unreachable");
    }

    [TestMethod]
    public async Task LongWait_ReportsProgressAtStartAndEveryTwentySeconds()
    {
        using FakeMod mod = new();
        await using WebApplication app = await StartWithCoreModuleAsync(mod.Url, "server");
        await using McpClient client = await ConnectAsync(app);
        ProgressRecorder recorder = new();

        CallToolResult result = await client.CallToolAsync("wait_flight_events",
            new Dictionary<string, object?> { ["since"] = 0, ["timeout_s"] = 22 }, recorder);

        JsonObject json = JsonNode.Parse(((TextContentBlock)result.Content[0]).Text)!.AsObject();
        Assert.AreEqual("timeout", json["error"]!["code"]!.GetValue<string>());
        ProgressNotificationValue[] reports = recorder.Reports;
        Assert.HasCount(2, reports);
        Assert.IsLessThan(1f, reports[0].Progress);
        Assert.IsInRange(20f, 21f, reports[1].Progress);
        Assert.IsTrue(reports.All(report => report.Total == 22f));
    }

    [TestMethod]
    public async Task ToolList_ProgressIsNotAnInput()
    {
        using FakeMod mod = new();
        await using WebApplication app = await StartWithCoreModuleAsync(mod.Url, "server");
        await using McpClient client = await ConnectAsync(app);

        McpClientTool tool = (await client.ListToolsAsync()).Single(t => t.Name == "wait_flight_events");

        string[] inputs = [.. tool.JsonSchema.GetProperty("properties").EnumerateObject().Select(property => property.Name)];
        CollectionAssert.AreEquivalent((string[])["since", "types", "timeout_s", "limit", "plan_id"], inputs);
    }

    private static void AssertFailureWithoutIsError(CallToolResult result, JsonObject json, string code)
    {
        Assert.IsFalse(json["ok"]!.GetValue<bool>(), json.ToJsonString());
        Assert.AreEqual(code, json["error"]!["code"]!.GetValue<string>());
        Assert.AreNotEqual(true, result.IsError, code);
    }

    /// <summary>Starts a server with the core module in its module folder and waits for the first generation.</summary>
    private async Task<WebApplication> StartWithCoreModuleAsync(string modUrl, string name)
    {
        string serverRoot = Path.Combine(root, name);
        string modulesDir = Path.Combine(serverRoot, "modules");
        Directory.CreateDirectory(modulesDir);
        string module = typeof(WaitFlightEventsTools).Assembly.Location;
        File.Copy(module, Path.Combine(modulesDir, Path.GetFileName(module)));
        FixtureModule.WriteManifest(modulesDir, [Path.GetFileName(module)]);

        WebApplication app = await TestServers.StartAsync(TestServers.Config(serverRoot, TestServers.FreePort(), modUrl));
        ModuleHost host = app.Services.GetRequiredService<ModuleHost>();
        for (int i = 0; i < 500 && host.Generation == 0; i++)
            await Task.Delay(20);
        Assert.AreEqual(1, host.Generation, host.LastError);
        return app;
    }

    private static Task<McpClient> ConnectAsync(WebApplication app)
        => McpClient.CreateAsync(new HttpClientTransport(new()
        {
            Endpoint = new Uri(new Uri(TestServers.Addresses(app).First()), "/mcp"),
            TransportMode = HttpTransportMode.StreamableHttp,
        }));

    private static async Task<JsonObject> CallAsync(McpClient client, Dictionary<string, object?> arguments)
        => (await CallWithResultAsync(client, arguments)).Json;

    private static async Task<(CallToolResult Result, JsonObject Json)> CallWithResultAsync(McpClient client,
        Dictionary<string, object?> arguments)
    {
        CallToolResult result = await client.CallToolAsync("wait_flight_events", arguments);
        return (result, JsonNode.Parse(((TextContentBlock)result.Content[0]).Text)!.AsObject());
    }

    /// <summary>Answers every request with a log that has no events, and counts the requests.</summary>
    private sealed class FakeMod : IDisposable
    {
        private readonly HttpListener listener = new();
        private int requestCount;

        public FakeMod()
        {
            Url = $"http://127.0.0.1:{TestServers.FreePort()}";
            listener.Prefixes.Add(Url + "/");
            listener.Start();
            byte[] body = Encoding.UTF8.GetBytes(new JsonObject
            {
                ["ok"] = true,
                ["data"] = new JsonObject { ["events"] = new JsonArray(), ["last_seq"] = 0 },
            }.ToJsonString());
            _ = Task.Run(async () =>
            {
                while (listener.IsListening)
                {
                    HttpListenerContext context;
                    try { context = await listener.GetContextAsync(); } catch (Exception) { return; }
                    Interlocked.Increment(ref requestCount);
                    context.Response.Headers[Protocol.VersionHeader] = Protocol.Version.ToString();
                    context.Response.ContentType = "application/json";
                    await context.Response.OutputStream.WriteAsync(body);
                    context.Response.Close();
                }
            });
        }

        public string Url { get; }

        public int RequestCount => Volatile.Read(ref requestCount);

        public void Dispose() => listener.Close();
    }
}
