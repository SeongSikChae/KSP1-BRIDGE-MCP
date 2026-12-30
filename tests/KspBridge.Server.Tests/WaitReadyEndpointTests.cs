using KspBridge.Server.Modules;
using KspBridge.Server.Modules.Core;
using KspBridge.Shared;
using Microsoft.AspNetCore.Builder;
using Microsoft.Extensions.DependencyInjection;
using ModelContextProtocol;
using ModelContextProtocol.Client;
using ModelContextProtocol.Protocol;
using System.Diagnostics;
using System.Net;
using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace KspBridge.Server.Tests;

[TestClass]
public sealed class WaitReadyEndpointTests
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
    public async Task OmittedNullAndLongTimeout_WaitThatLong()
    {
        using FakeMod mod = new(ready: false);
        await using WebApplication app = await StartWithCoreModuleAsync(mod);
        await using McpClient client = await ConnectAsync(app);

        Task<(JsonObject Json, TimeSpan Elapsed)> omitted = CallAsync(client, null);
        Task<(JsonObject Json, TimeSpan Elapsed)> nullValue = CallAsync(client, "null");
        Task<(JsonObject Json, TimeSpan Elapsed)> longer = CallAsync(client, "65");

        AssertNotReadyBetween(await omitted, 60, 61);
        AssertNotReadyBetween(await nullValue, 60, 61);
        AssertNotReadyBetween(await longer, 65, 66);
    }

    [TestMethod]
    public async Task TimeoutAtBounds_IsAccepted()
    {
        using FakeMod mod = new(ready: true);
        await using WebApplication app = await StartWithCoreModuleAsync(mod);
        await using McpClient client = await ConnectAsync(app);

        foreach (string timeout in (string[])["0.001", "300"])
        {
            (JsonObject json, _) = await CallAsync(client, timeout);
            Assert.IsTrue(json["ok"]!.GetValue<bool>(), timeout + ": " + json.ToJsonString());
        }
    }

    [TestMethod]
    public async Task InvalidTimeout_BadRequestWithoutStatusQuery()
    {
        using FakeMod mod = new(ready: true);
        await using WebApplication app = await StartWithCoreModuleAsync(mod);
        await using McpClient client = await ConnectAsync(app);

        foreach (string timeout in (string[])["\"5\"", "true", "[1]", "{\"a\":1}", "0", "-1", "300.5", "301"])
        {
            (JsonObject json, _) = await CallAsync(client, timeout);
            Assert.IsFalse(json["ok"]!.GetValue<bool>(), timeout + ": " + json.ToJsonString());
            Assert.AreEqual("bad_request", json["error"]!["code"]!.GetValue<string>(), timeout);
        }
        Assert.AreEqual(0, mod.RequestCount);
    }

    [TestMethod]
    public async Task ToolList_MarksWaitReadyReadOnly()
    {
        using FakeMod mod = new(ready: true);
        await using WebApplication app = await StartWithCoreModuleAsync(mod);
        await using McpClient client = await ConnectAsync(app);

        McpClientTool tool = (await client.ListToolsAsync()).Single(t => t.Name == "wait_ready");

        Assert.IsTrue(tool.ProtocolTool.Annotations?.ReadOnlyHint);
    }

    [TestMethod]
    public async Task LongWait_ReportsProgressAtStartAndEveryTwentySeconds()
    {
        using FakeMod mod = new(ready: false);
        await using WebApplication app = await StartWithCoreModuleAsync(mod);
        await using McpClient client = await ConnectAsync(app);
        ProgressRecorder recorder = new();

        CallToolResult result = await client.CallToolAsync("wait_ready",
            new Dictionary<string, object?> { ["timeout_s"] = 22 }, recorder);

        JsonObject json = JsonNode.Parse(((TextContentBlock)result.Content[0]).Text)!.AsObject();
        Assert.AreEqual("not_ready", json["error"]!["code"]!.GetValue<string>());
        ProgressNotificationValue[] reports = recorder.Reports;
        Assert.HasCount(2, reports);
        Assert.IsLessThan(1f, reports[0].Progress);
        Assert.IsInRange(20f, 21f, reports[1].Progress);
        Assert.IsTrue(reports.All(report => report.Total == 22f));
    }

    [TestMethod]
    public async Task ToolList_ProgressIsNotAnInput()
    {
        using FakeMod mod = new(ready: true);
        await using WebApplication app = await StartWithCoreModuleAsync(mod);
        await using McpClient client = await ConnectAsync(app);

        McpClientTool tool = (await client.ListToolsAsync()).Single(t => t.Name == "wait_ready");

        string[] inputs = [.. tool.JsonSchema.GetProperty("properties").EnumerateObject().Select(property => property.Name)];
        CollectionAssert.AreEquivalent((string[])["timeout_s"], inputs);
    }

    /// <summary>core 모듈을 모듈 폴더에 둔 서버를 띄우고 첫 세대가 올라온 뒤 돌려준다.</summary>
    private async Task<WebApplication> StartWithCoreModuleAsync(FakeMod mod)
    {
        string modulesDir = Path.Combine(root, "modules");
        Directory.CreateDirectory(modulesDir);
        string module = typeof(WaitReadyTools).Assembly.Location;
        File.Copy(module, Path.Combine(modulesDir, Path.GetFileName(module)));
        FixtureModule.WriteManifest(modulesDir, [Path.GetFileName(module)]);

        WebApplication app = await TestServers.StartAsync(TestServers.Config(root, TestServers.FreePort(), mod.Url));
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

    /// <param name="timeout">인자 <c>timeout_s</c>로 보낼 JSON 값. null이면 인자를 보내지 않는다.</param>
    private static async Task<(JsonObject Json, TimeSpan Elapsed)> CallAsync(McpClient client, string? timeout)
    {
        Dictionary<string, object?> arguments = [];
        if (timeout is not null)
            arguments["timeout_s"] = JsonSerializer.Deserialize<JsonElement>(timeout);
        long calledAt = Stopwatch.GetTimestamp();
        CallToolResult result = await client.CallToolAsync("wait_ready", arguments);
        TimeSpan elapsed = Stopwatch.GetElapsedTime(calledAt);
        return (JsonNode.Parse(((TextContentBlock)result.Content[0]).Text)!.AsObject(), elapsed);
    }

    private static void AssertNotReadyBetween((JsonObject Json, TimeSpan Elapsed) answer, int atLeastSeconds, int atMostSeconds)
    {
        Assert.IsFalse(answer.Json["ok"]!.GetValue<bool>(), answer.Json.ToJsonString());
        Assert.AreEqual("not_ready", answer.Json["error"]!["code"]!.GetValue<string>());
        Assert.IsFalse(answer.Json.ContainsKey("data"));
        Assert.IsGreaterThanOrEqualTo(TimeSpan.FromSeconds(atLeastSeconds), answer.Elapsed);
        Assert.IsLessThanOrEqualTo(TimeSpan.FromSeconds(atMostSeconds), answer.Elapsed);
    }

    /// <summary>늘 같은 상태를 돌려주고 받은 요청을 세는 가짜 Mod HTTP 엔드포인트.</summary>
    private sealed class FakeMod : IDisposable
    {
        private readonly HttpListener listener = new();
        private int requestCount;

        public FakeMod(bool ready)
        {
            Url = $"http://127.0.0.1:{TestServers.FreePort()}";
            listener.Prefixes.Add(Url + "/");
            listener.Start();
            byte[] body = Encoding.UTF8.GetBytes(new JsonObject
            {
                ["ok"] = true,
                ["data"] = new JsonObject
                {
                    ["scene"] = "SPACECENTER",
                    ["ready"] = ready,
                    ["not_ready_reason"] = ready ? null : "game is loading",
                },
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
