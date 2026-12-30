using KspBridge.Server.Bridge;
using KspBridge.Server.Contracts;
using KspBridge.Server.Modules.Core;
using System.Diagnostics;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace KspBridge.Server.Tests;

[TestClass]
public sealed class WaitReadyTests
{
    private static readonly TimeSpan Second = TimeSpan.FromSeconds(1);

    [TestMethod]
    public async Task BecomesReadyWhileWaiting_ReturnsWithinOneSecond()
    {
        TimeSpan readyAfter = TimeSpan.FromSeconds(1.2);
        long origin = Stopwatch.GetTimestamp();
        RecordingBridge bridge = new((_, _) => Task.FromResult(Stopwatch.GetElapsedTime(origin) < readyAfter ? NotReady() : Ready()));

        Answer answer = await CallAsync(bridge, 10);

        AssertSuccess(answer);
        TimeSpan sinceReady = Stopwatch.GetElapsedTime(origin, answer.AnsweredAt) - readyAfter;
        Assert.IsGreaterThanOrEqualTo(TimeSpan.Zero, sinceReady);
        Assert.IsLessThanOrEqualTo(Second, sinceReady);
    }

    [TestMethod]
    public async Task ReadyOnFirstQuery_ReturnsWithinOneSecond()
    {
        RecordingBridge bridge = new((_, _) => Task.FromResult(Ready("FLIGHT")));

        Answer answer = await CallAsync(bridge, 5);

        AssertSuccess(answer);
        Assert.IsLessThanOrEqualTo(Second, answer.Elapsed);
        Assert.AreEqual("FLIGHT", answer.Json["data"]!["scene"]!.GetValue<string>());
        double waited = answer.Json["data"]!["waited_s"]!.GetValue<double>();
        Assert.IsGreaterThanOrEqualTo(0.0, waited);
        Assert.IsLessThanOrEqualTo(answer.Elapsed.TotalSeconds, waited);
    }

    [TestMethod]
    public async Task NeverReady_FailsNotReadyAtDeadline()
    {
        TimeSpan timeout = TimeSpan.FromSeconds(1.1);
        RecordingBridge bridge = new((_, _) => Task.FromResult(NotReady()));

        Answer answer = await CallAsync(bridge, 1.1);

        AssertFailure(answer, "not_ready");
        Assert.IsGreaterThanOrEqualTo(timeout, answer.Elapsed);
        Assert.IsLessThanOrEqualTo(timeout + Second, answer.Elapsed);
        foreach (Query query in bridge.Queries.Skip(1))
            Assert.IsLessThanOrEqualTo(timeout, Stopwatch.GetElapsedTime(answer.CalledAt, query.StartedAt));
    }

    [TestMethod]
    public async Task SlowQueryAcrossDeadline_FailsWithinOneSecondOfItsEnd()
    {
        RecordingBridge bridge = new(async (index, _) =>
        {
            if (index == 1)
                await Task.Delay(TimeSpan.FromSeconds(1.5));
            return NotReady();
        });

        Answer answer = await CallAsync(bridge, 1);

        AssertFailure(answer, "not_ready");
        Assert.IsGreaterThanOrEqualTo(Second, answer.Elapsed);
        Assert.HasCount(2, bridge.Queries);
        Assert.IsLessThanOrEqualTo(Second, Stopwatch.GetElapsedTime(answer.CalledAt, bridge.Queries[1].StartedAt));
        Assert.IsLessThanOrEqualTo(Second, Stopwatch.GetElapsedTime(bridge.Queries[1].EndedAt, answer.AnsweredAt));
    }

    [TestMethod]
    public async Task NotReadyMessage_CarriesLastSceneAndReason()
    {
        const string reason = "scene EDITOR is loading";

        string always = await MessageAsync((_, _) => Task.FromResult(NotReady("EDITOR", reason)));
        StringAssert.Contains(always, "EDITOR");
        StringAssert.Contains(always, reason);

        string busy = await MessageAsync((_, _) => Task.FromResult(Busy()));
        StringAssert.Contains(busy, "last scene: unknown");
        StringAssert.Contains(busy, "mod_busy");

        string busyAfterScene = await MessageAsync((index, _) => Task.FromResult(index == 0 ? NotReady("FLIGHT", reason) : Busy()));
        StringAssert.Contains(busyAfterScene, "FLIGHT");
        StringAssert.Contains(busyAfterScene, "mod_busy");

        static async Task<string> MessageAsync(Func<int, CancellationToken, Task<BridgeResult>> script)
        {
            Answer answer = await CallAsync(new RecordingBridge(script), 0.6);
            AssertFailure(answer, "not_ready");
            return answer.Json["error"]!["message"]!.GetValue<string>();
        }
    }

    [TestMethod]
    public async Task NoListener_FailsModUnreachable()
    {
        using BridgeClient client = new(new HttpClient(), new Uri($"http://127.0.0.1:{TestServers.FreePort()}"),
            TimeSpan.FromMilliseconds(3000));
        RecordingBridge bridge = new((_, token) => client.CallAsync("core", "status", null, token));

        Answer answer = await CallAsync(bridge, 10);

        AssertFailure(answer, "mod_unreachable");
        Assert.HasCount(1, bridge.Queries);
        Assert.IsLessThanOrEqualTo(Second, Stopwatch.GetElapsedTime(bridge.Queries[0].EndedAt, answer.AnsweredAt));
    }

    [TestMethod]
    [DataRow("protocol_mismatch", "Protocol mismatch: server 1, mod 2. Deploy matching builds.")]
    [DataRow("logic_not_loaded", "no mod logic is loaded")]
    public async Task StatusError_ReturnsSameCodeAndMessage(string code, string message)
    {
        RecordingBridge bridge = new((_, _) => Task.FromResult(BridgeResult.Failure(code, message)));

        Answer answer = await CallAsync(bridge, 10);

        AssertFailure(answer, code);
        Assert.AreEqual(message, answer.Json["error"]!["message"]!.GetValue<string>());
        Assert.IsLessThanOrEqualTo(Second, Stopwatch.GetElapsedTime(bridge.Queries[^1].EndedAt, answer.AnsweredAt));
    }

    [TestMethod]
    public async Task ModBusy_KeepsWaitingUntilReady()
    {
        RecordingBridge bridge = new((index, _) => Task.FromResult(index == 0 ? Busy() : Ready()));

        Answer answer = await CallAsync(bridge, 5);

        AssertSuccess(answer);
        Assert.HasCount(2, bridge.Queries);
        Assert.IsLessThanOrEqualTo(Second, Stopwatch.GetElapsedTime(bridge.Queries[1].EndedAt, answer.AnsweredAt));
    }

    [TestMethod]
    public async Task Cancelled_StartsNoMoreQueries()
    {
        // 부르기 전에 취소
        RecordingBridge before = new((_, _) => Task.FromResult(NotReady()));
        using (CancellationTokenSource cancelled = new())
        {
            cancelled.Cancel();
            Task call = CallAsync(before, 10, cancelled.Token);
            await Task.Delay(Second);
            await EndCancelledAsync(call);
        }
        Assert.IsEmpty(before.Queries);

        // 조회 사이에 기다리는 중에 취소
        RecordingBridge between = new((_, _) => Task.FromResult(NotReady()));
        await AssertNoQueryAfterCancelAsync(between, TimeSpan.FromSeconds(0.6));
        Assert.IsNotEmpty(between.Queries);

        // 취소를 무시하고 끝나는 조회 중에 취소
        RecordingBridge during = new(async (_, _) =>
        {
            await Task.Delay(Second);
            return NotReady();
        });
        await AssertNoQueryAfterCancelAsync(during, TimeSpan.FromSeconds(0.5));
        Assert.HasCount(1, during.Queries);

        static async Task AssertNoQueryAfterCancelAsync(RecordingBridge bridge, TimeSpan cancelAfter)
        {
            using CancellationTokenSource source = new();
            Task call = CallAsync(bridge, 10, source.Token);
            await Task.Delay(cancelAfter);
            long cancelledAt = Stopwatch.GetTimestamp();
            source.Cancel();
            await Task.Delay(Second);
            Assert.IsFalse(bridge.Queries.Any(q => q.StartedAt >= cancelledAt), "a query started after the cancellation");
            await EndCancelledAsync(call);
        }

        static async Task EndCancelledAsync(Task call)
        {
            try { await call; } catch (OperationCanceledException) { }
        }
    }

    [TestMethod]
    public async Task OverlappingCalls_AnswerIndependently()
    {
        TimeSpan readyAfter = TimeSpan.FromSeconds(2);
        long origin = Stopwatch.GetTimestamp();
        RecordingBridge bridge = new((_, _) => Task.FromResult(Stopwatch.GetElapsedTime(origin) < readyAfter ? NotReady() : Ready()));

        Task<Answer> shortCall = CallAsync(bridge, 1);
        Task<Answer> longCall = CallAsync(bridge, 10);
        Answer first = await shortCall;
        Answer second = await longCall;

        AssertFailure(first, "not_ready");
        Assert.IsGreaterThanOrEqualTo(Second, first.Elapsed);
        Assert.IsLessThanOrEqualTo(TimeSpan.FromSeconds(2), first.Elapsed);
        AssertSuccess(second);
        TimeSpan sinceReady = Stopwatch.GetElapsedTime(origin, second.AnsweredAt) - readyAfter;
        Assert.IsGreaterThanOrEqualTo(TimeSpan.Zero, sinceReady);
        Assert.IsLessThanOrEqualTo(Second, sinceReady);
    }

    [TestMethod]
    public async Task QueryInFlightAtDeadline_Ready_Succeeds()
    {
        RecordingBridge bridge = SlowSecondQuery(Ready());

        Answer answer = await CallAsync(bridge, 1);

        AssertSuccess(answer);
        AssertAnsweredAfterSlowQuery(bridge, answer);
    }

    [TestMethod]
    public async Task QueryInFlightAtDeadline_Error_ReturnsThatError()
    {
        const string message = "Protocol mismatch: server 1, mod 2.";
        RecordingBridge bridge = SlowSecondQuery(BridgeResult.Failure("protocol_mismatch", message));

        Answer answer = await CallAsync(bridge, 1);

        AssertFailure(answer, "protocol_mismatch");
        Assert.AreEqual(message, answer.Json["error"]!["message"]!.GetValue<string>());
        AssertAnsweredAfterSlowQuery(bridge, answer);
    }

    [TestMethod]
    [DataRow("ready", null)]
    [DataRow("protocol_mismatch", "protocol_mismatch")]
    [DataRow("not_ready", "not_ready")]
    [DataRow("mod_busy", "not_ready")]
    public async Task FirstQueryOutlastsTimeout_AnswersByItsResult(string first, string? expectedError)
    {
        BridgeResult result = first switch
        {
            "ready" => Ready(),
            "not_ready" => NotReady(),
            "mod_busy" => Busy(),
            _ => BridgeResult.Failure(first, "the status query failed"),
        };
        RecordingBridge bridge = new(async (_, _) =>
        {
            await Task.Delay(TimeSpan.FromSeconds(0.2));
            return result;
        });

        Answer answer = await CallAsync(bridge, 0.001);

        if (expectedError is null)
            AssertSuccess(answer);
        else
            AssertFailure(answer, expectedError);
        if (expectedError == "protocol_mismatch")
            Assert.AreEqual("the status query failed", answer.Json["error"]!["message"]!.GetValue<string>());
        Assert.HasCount(1, bridge.Queries);
        Assert.IsLessThanOrEqualTo(Second, Stopwatch.GetElapsedTime(bridge.Queries[0].EndedAt, answer.AnsweredAt));
    }

    [TestMethod]
    public async Task NextQuery_WaitsAfterPreviousResult()
    {
        RecordingBridge bridge = new(async (index, _) =>
        {
            if (index % 2 == 1)
                await Task.Delay(TimeSpan.FromMilliseconds(300));
            return NotReady();
        });

        await CallAsync(bridge, 2);

        IReadOnlyList<Query> queries = bridge.Queries;
        Assert.IsGreaterThanOrEqualTo(2, queries.Count);
        for (int i = 1; i < queries.Count; i++)
        {
            Assert.IsGreaterThanOrEqualTo(TimeSpan.FromMilliseconds(250),
                Stopwatch.GetElapsedTime(queries[i - 1].EndedAt, queries[i].StartedAt));
        }
    }

    private static BridgeResult Ready(string scene = "SPACECENTER")
        => BridgeResult.Success(new JsonObject { ["scene"] = scene, ["ready"] = true, ["not_ready_reason"] = null });

    private static BridgeResult NotReady(string scene = "FLIGHT", string reason = "flight scene is not ready")
        => BridgeResult.Success(new JsonObject { ["scene"] = scene, ["ready"] = false, ["not_ready_reason"] = reason });

    private static BridgeResult Busy()
        => BridgeResult.Failure("mod_busy", "the game did not start the request in time");

    /// <summary>첫 조회는 준비 아님, 둘째 조회는 1.5초 걸려 <paramref name="second"/>를 돌려준다.</summary>
    private static RecordingBridge SlowSecondQuery(BridgeResult second) => new(async (index, _) =>
    {
        if (index == 0)
            return NotReady();
        await Task.Delay(TimeSpan.FromSeconds(1.5));
        return second;
    });

    private static void AssertAnsweredAfterSlowQuery(RecordingBridge bridge, Answer answer)
    {
        Assert.HasCount(2, bridge.Queries);
        Assert.IsGreaterThan(Second, Stopwatch.GetElapsedTime(answer.CalledAt, bridge.Queries[1].EndedAt));
        Assert.IsLessThanOrEqualTo(Second, Stopwatch.GetElapsedTime(bridge.Queries[1].EndedAt, answer.AnsweredAt));
    }

    private static async Task<Answer> CallAsync(IBridgeClient bridge, double timeoutSeconds, CancellationToken cancellationToken = default)
    {
        JsonElement timeout = JsonSerializer.SerializeToElement(timeoutSeconds);
        long calledAt = Stopwatch.GetTimestamp();
        string text = await new WaitReadyTools(bridge).WaitReady(timeout, cancellationToken: cancellationToken);
        long answeredAt = Stopwatch.GetTimestamp();
        return new Answer(JsonNode.Parse(text)!.AsObject(), calledAt, answeredAt);
    }

    private static void AssertSuccess(Answer answer)
    {
        Assert.IsTrue(answer.Json["ok"]!.GetValue<bool>(), answer.Json.ToJsonString());
        Assert.IsTrue(answer.Json["data"]!["ready"]!.GetValue<bool>());
    }

    private static void AssertFailure(Answer answer, string code)
    {
        Assert.IsFalse(answer.Json["ok"]!.GetValue<bool>(), answer.Json.ToJsonString());
        Assert.AreEqual(code, answer.Json["error"]!["code"]!.GetValue<string>());
        Assert.IsFalse(answer.Json.ContainsKey("data"));
    }

    private sealed record Answer(JsonObject Json, long CalledAt, long AnsweredAt)
    {
        public TimeSpan Elapsed => Stopwatch.GetElapsedTime(CalledAt, AnsweredAt);
    }

    /// <summary>상태 조회 하나의 시작·끝 시각(<see cref="Stopwatch.GetTimestamp"/>). 끝나지 않은 조회의 끝은 0이다.</summary>
    private readonly record struct Query(long StartedAt, long EndedAt);

    /// <summary>대본대로 상태 조회에 답하고 조회의 시각을 적는 Mod 클라이언트.</summary>
    private sealed class RecordingBridge(Func<int, CancellationToken, Task<BridgeResult>> script) : IBridgeClient
    {
        private readonly Lock gate = new();
        private readonly List<Query> queries = [];

        public IReadOnlyList<Query> Queries
        {
            get
            {
                lock (gate)
                    return [.. queries];
            }
        }

        public async Task<BridgeResult> CallAsync(string module, string op, JsonNode? args = null, CancellationToken cancellationToken = default)
        {
            Assert.AreEqual("core/status", module + "/" + op);
            int index;
            lock (gate)
            {
                index = queries.Count;
                queries.Add(new Query(Stopwatch.GetTimestamp(), 0));
            }
            BridgeResult result = await script(index, cancellationToken);
            lock (gate)
                queries[index] = queries[index] with { EndedAt = Stopwatch.GetTimestamp() };
            return result;
        }

        public Task<BridgeResult> GetLoaderStatusAsync(CancellationToken cancellationToken = default) => throw new NotSupportedException();

        public Task<BridgeResult> ReloadModAsync(CancellationToken cancellationToken = default) => throw new NotSupportedException();
    }
}
