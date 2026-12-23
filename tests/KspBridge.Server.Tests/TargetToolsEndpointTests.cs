using KspBridge.Server.Modules;
using KspBridge.Server.Modules.Target;
using KspBridge.Shared;
using Microsoft.AspNetCore.Builder;
using Microsoft.Extensions.DependencyInjection;
using ModelContextProtocol.Client;
using System.Net;
using System.Text;
using System.Text.Json;

namespace KspBridge.Server.Tests;

[TestClass]
public sealed class TargetToolsEndpointTests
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
    public async Task SetTarget_PassesEveryArgumentOnAsItCame()
    {
        using RecordingMod mod = new();
        await using WebApplication app = await StartWithTargetModuleAsync(mod);
        await using McpClient client = await ConnectAsync(app);

        await client.CallToolAsync("set_target", Arguments("{\"vessel_id\":5,\"part_id\":null,\"body\":true,\"name\":\"x\"}"));
        await client.CallToolAsync("set_target", Arguments("{\"module_index\":1e400}"));

        CollectionAssert.AreEqual(
            new[]
            {
                ("/api/target/set", "{\"vessel_id\":5,\"part_id\":null,\"body\":true,\"name\":\"x\"}"),
                ("/api/target/set", "{\"module_index\":\"1e400\"}"),
            },
            mod.Requests);
    }

    [TestMethod]
    public async Task ClearAndGetTarget_PassNoArguments()
    {
        using RecordingMod mod = new();
        await using WebApplication app = await StartWithTargetModuleAsync(mod);
        await using McpClient client = await ConnectAsync(app);

        await client.CallToolAsync("clear_target", Arguments("{\"vessel_id\":5}"));
        await client.CallToolAsync("get_target", Arguments("{\"body\":\"Mun\"}"));

        CollectionAssert.AreEqual(new[] { ("/api/target/clear", "{}"), ("/api/target/get", "{}") }, mod.Requests);
    }

    [TestMethod]
    public async Task ToolList_DoesNotMarkGetTargetReadOnly()
    {
        using RecordingMod mod = new();
        await using WebApplication app = await StartWithTargetModuleAsync(mod);
        await using McpClient client = await ConnectAsync(app);

        IList<McpClientTool> tools = await client.ListToolsAsync();

        foreach (string name in (string[])["set_target", "clear_target", "get_target"])
        {
            McpClientTool tool = tools.Single(t => t.Name == name);
            Assert.AreNotEqual(true, tool.ProtocolTool.Annotations?.ReadOnlyHint, name);
            Assert.AreEqual(false, tool.ProtocolTool.Annotations?.DestructiveHint, name);
        }
    }

    private static Dictionary<string, object?> Arguments(string json)
    {
        using JsonDocument document = JsonDocument.Parse(json);
        return document.RootElement.EnumerateObject().ToDictionary(p => p.Name, p => (object?)p.Value.Clone());
    }

    /// <summary>target 모듈을 모듈 폴더에 둔 서버를 띄우고 첫 세대가 올라온 뒤 돌려준다.</summary>
    private async Task<WebApplication> StartWithTargetModuleAsync(RecordingMod mod)
    {
        string modulesDir = Path.Combine(root, "modules");
        Directory.CreateDirectory(modulesDir);
        string module = typeof(TargetTools).Assembly.Location;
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

    /// <summary>받은 요청의 경로와 본문을 차례로 적고 늘 빈 성공을 돌려주는 가짜 Mod HTTP 엔드포인트.</summary>
    private sealed class RecordingMod : IDisposable
    {
        private readonly HttpListener listener = new();
        private readonly List<(string Path, string Body)> requests = [];

        public RecordingMod()
        {
            Url = $"http://127.0.0.1:{TestServers.FreePort()}";
            listener.Prefixes.Add(Url + "/");
            listener.Start();
            byte[] answer = Encoding.UTF8.GetBytes("{\"ok\":true,\"data\":{}}");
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
                    await context.Response.OutputStream.WriteAsync(answer);
                    context.Response.Close();
                }
            });
        }

        public string Url { get; }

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
