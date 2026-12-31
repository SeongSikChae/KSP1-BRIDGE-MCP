using KspBridge.Server.Modules;
using KspBridge.Server.Modules.Tower;
using KspBridge.Shared;
using Microsoft.AspNetCore.Builder;
using Microsoft.Extensions.DependencyInjection;
using ModelContextProtocol.Client;
using ModelContextProtocol.Protocol;
using System.Net;
using System.Text;
using System.Text.Json.Nodes;

namespace KspBridge.Server.Tests;

[TestClass]
public sealed class TowerToolsEndpointTests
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
    public async Task Tools_CallTheTowerRoutes()
    {
        const string data = "{\"towers\":[{\"tower\":1,\"state\":\"open\",\"caught\":null}],\"limits\":{\"height_m\":2}}";
        const string error = "{\"code\":\"not_ready\",\"message\":\"there is no active vessel\"}";
        using AnsweringMod mod = new("{\"ok\":true,\"data\":" + data + "}");
        await using WebApplication app = await StartWithTowerModuleAsync(mod);
        await using McpClient client = await ConnectAsync(app);
        string[] tools = ["create_tower", "delete_tower", "get_tower"];

        foreach (string tool in tools)
            await AssertAnswerAsync(client, tool, "{\"ok\":true,\"data\":" + data + "}");
        mod.Answer = "{\"ok\":false,\"error\":" + error + "}";
        foreach (string tool in tools)
            await AssertAnswerAsync(client, tool, "{\"ok\":false,\"error\":" + error + "}");

        CollectionAssert.AreEqual(
            new[]
            {
                ("/api/tower/create", "{}"), ("/api/tower/delete", "{}"), ("/api/tower/get", "{}"),
                ("/api/tower/create", "{}"), ("/api/tower/delete", "{}"), ("/api/tower/get", "{}"),
            },
            mod.Requests);
    }

    [TestMethod]
    public async Task Arguments_ReachTheModAsSent()
    {
        const string refused = "{\"ok\":false,\"error\":{\"code\":\"bad_request\",\"message\":\"'tower' must be the number 1 or 2\"}}";
        using AnsweringMod mod = new(refused);
        await using WebApplication app = await StartWithTowerModuleAsync(mod);
        await using McpClient client = await ConnectAsync(app);

        await AssertAnswerAsync(client, "catch_vessel", refused);
        await AssertAnswerAsync(client, "catch_vessel", refused, new() { ["tower"] = "1" });
        await AssertAnswerAsync(client, "catch_vessel", refused, new() { ["part_id"] = 1.5 });
        await AssertAnswerAsync(client, "release_vessel", refused, new() { ["tower"] = 3 });

        (string Path, string Body)[] requests = mod.Requests;
        CollectionAssert.AreEqual(
            new[] { "/api/tower/catch", "/api/tower/catch", "/api/tower/catch", "/api/tower/release" },
            requests.Select(r => r.Path).ToArray());
        string[] sent = ["{}", "{\"tower\":\"1\"}", "{\"part_id\":1.5}", "{\"tower\":3}"];
        for (int i = 0; i < sent.Length; i++)
            Assert.IsTrue(JsonNode.DeepEquals(JsonNode.Parse(sent[i]), JsonNode.Parse(requests[i].Body)), requests[i].Body);
    }

    private static async Task AssertAnswerAsync(McpClient client, string tool, string expected,
        Dictionary<string, object?>? arguments = null)
    {
        CallToolResult result = await client.CallToolAsync(tool, arguments);
        string text = ((TextContentBlock)result.Content[0]).Text;
        Assert.IsTrue(JsonNode.DeepEquals(JsonNode.Parse(expected), JsonNode.Parse(text)), tool + ": " + text);
    }

    /// <summary>tower 모듈을 모듈 폴더에 둔 서버를 띄우고 첫 세대가 올라온 뒤 돌려준다.</summary>
    private async Task<WebApplication> StartWithTowerModuleAsync(AnsweringMod mod)
    {
        string modulesDir = Path.Combine(root, "modules");
        Directory.CreateDirectory(modulesDir);
        string module = typeof(TowerTools).Assembly.Location;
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

    /// <summary>받은 요청의 경로와 본문을 차례로 적고 <see cref="Answer"/>를 돌려주는 가짜 Mod HTTP 엔드포인트.</summary>
    private sealed class AnsweringMod : IDisposable
    {
        private readonly HttpListener listener = new();
        private readonly List<(string Path, string Body)> requests = [];
        private volatile string answer;

        public AnsweringMod(string answer)
        {
            this.answer = answer;
            Url = $"http://127.0.0.1:{TestServers.FreePort()}";
            listener.Prefixes.Add(Url + "/");
            listener.Start();
            _ = Task.Run(async () =>
            {
                while (listener.IsListening)
                {
                    HttpListenerContext context;
                    try { context = await listener.GetContextAsync(); } catch (Exception) { return; }
                    using (StreamReader reader = new(context.Request.InputStream, Encoding.UTF8))
                    {
                        string body = await reader.ReadToEndAsync();
                        lock (requests)
                            requests.Add((context.Request.Url!.AbsolutePath, body));
                    }
                    context.Response.Headers[Protocol.VersionHeader] = Protocol.Version.ToString();
                    context.Response.ContentType = "application/json";
                    await context.Response.OutputStream.WriteAsync(Encoding.UTF8.GetBytes(this.answer));
                    context.Response.Close();
                }
            });
        }

        public string Url { get; }

        public string Answer
        {
            set => answer = value;
        }

        public (string Path, string Body)[] Requests
        {
            get
            {
                lock (requests)
                    return [.. requests];
            }
        }

        public void Dispose() => listener.Close();
    }
}
