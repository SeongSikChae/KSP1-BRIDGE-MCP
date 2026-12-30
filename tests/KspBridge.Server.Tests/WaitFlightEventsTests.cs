using KspBridge.Server.Bridge;
using KspBridge.Server.Contracts;
using KspBridge.Server.Modules.Core;
using ModelContextProtocol.Protocol;
using System.Diagnostics;
using System.Net;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace KspBridge.Server.Tests;

[TestClass]
public sealed class WaitFlightEventsTests
{
    private static readonly TimeSpan Second = TimeSpan.FromSeconds(1);
    private const string PlanCompleted = "[\"plan_completed\"]";

    [TestMethod]
    public async Task SinceMissingOrNull_BadRequestWithoutQuery()
    {
        EventLogBridge bridge = new([Event(1, "step_started")]);

        AssertRejected(await CallAsync(bridge, since: null), bridge);
        AssertRejected(await CallAsync(bridge, since: "null"), bridge);
    }

    [TestMethod]
    public async Task InvalidSince_BadRequestWithoutQuery()
    {
        EventLogBridge bridge = new([Event(1, "step_started")]);

        foreach (string since in (string[])["\"5\"", "true", "[1]", "{\"a\":1}", "1.5", "-1", "-0.5"])
            AssertRejected(await CallAsync(bridge, since: since), bridge, since);
    }

    [TestMethod]
    public async Task NoTypeFilter_FirstEventMatches()
    {
        foreach (string? types in (string?[])[null, "null", "[]"])
        {
            EventLogBridge bridge = new([Event(4, "step_started"), Event(5, "plan_completed")]);

            Answer answer = await CallAsync(bridge, since: "3", types: types, timeout: "5");

            AssertSuccess(answer, "matched", 4);
        }
    }

    [TestMethod]
    public async Task TypeFilter_WaitsForListedType()
    {
        ScriptedEvent[] script = [Event(1, "step_started"), Event(2, "step_completed"), Event(3, "plan_completed", at: 0.6)];
        EventLogBridge bridge = new(script);

        Answer answer = await CallAsync(bridge, types: "[\"plan_completed\",\"plan_aborted\"]", timeout: "5");

        AssertSuccess(answer, "matched", 1, 2, 3);
        Assert.IsGreaterThanOrEqualTo(TimeSpan.FromSeconds(0.6), Stopwatch.GetElapsedTime(bridge.Origin, answer.AnsweredAt));

        Answer unlisted = await CallAsync(new EventLogBridge(script), types: "[\"plan_aborted\"]", timeout: "1.1");

        AssertFailure(unlisted, "timeout");
    }

    [TestMethod]
    public async Task DuplicateTypes_SameAnswerAsDeduplicated()
    {
        ScriptedEvent[] script = [Event(1, "step_started"), Event(2, "plan_completed")];

        Answer duplicated = await CallAsync(new EventLogBridge(script),
            types: "[\"plan_completed\",\"plan_completed\",\"step_started\",\"plan_completed\"]", timeout: "5");
        Answer deduplicated = await CallAsync(new EventLogBridge(script), types: "[\"plan_completed\",\"step_started\"]", timeout: "5");

        AssertSuccess(duplicated, "matched", 1);
        AssertSuccess(deduplicated, "matched", 1);
        Assert.IsTrue(JsonNode.DeepEquals(duplicated.Json["data"], deduplicated.Json["data"]));
    }

    [TestMethod]
    public async Task InvalidTypesValue_BadRequestWithoutQuery()
    {
        EventLogBridge bridge = new([Event(1, "step_started")]);

        foreach (string types in (string[])["\"plan_completed\"", "5", "true", "{\"a\":1}", "[1]", "[null]", "[[\"plan_completed\"]]"])
            AssertRejected(await CallAsync(bridge, types: types), bridge, types);
    }

    [TestMethod]
    public async Task UnknownTypeName_BadRequestWithoutQuery()
    {
        CallToolResult listed = new CoreTools(null!, null!).ListEventTypes();
        JsonArray items = JsonNode.Parse(((TextContentBlock)listed.Content[0]).Text)!["data"]!.AsArray();
        string[] typeNames = [.. items.Where(i => i!["description"]!.GetValue<string>().StartsWith("Event type: ", StringComparison.Ordinal))
            .Select(i => i!["name"]!.GetValue<string>())];
        string[] fieldNames = [.. items.Select(i => i!["name"]!.GetValue<string>()).Except(typeNames)];
        Assert.IsNotEmpty(typeNames);
        Assert.IsNotEmpty(fieldNames);

        EventLogBridge known = new([Event(1, "step_started")]);
        foreach (string name in typeNames)
        {
            Answer answer = await CallAsync(known, types: JsonSerializer.Serialize(new[] { name }), timeout: "0.01");
            Assert.IsFalse(IsBadRequest(answer), name + ": " + answer.Json.ToJsonString());
        }

        EventLogBridge bridge = new([Event(1, "step_started")]);
        foreach (string name in fieldNames)
            AssertRejected(await CallAsync(bridge, types: JsonSerializer.Serialize(new[] { name })), bridge, name);
        foreach (string types in (string[])["[\"Plan_Completed\"]", "[\" plan_completed\"]", "[\"\"]", "[\"nope\"]", "[\"plan_completed\",\"nope\"]"])
            AssertRejected(await CallAsync(bridge, types: types), bridge, types);
    }

    [TestMethod]
    public async Task OmittedAndNullTimeout_WaitsSixtySeconds()
    {
        EventLogBridge bridge = new([]);

        Task<Answer> omitted = CallAsync(bridge, timeout: null);
        Task<Answer> nullValue = CallAsync(bridge, timeout: "null");

        foreach (Answer answer in new[] { await omitted, await nullValue })
        {
            AssertFailure(answer, "timeout");
            Assert.IsGreaterThanOrEqualTo(TimeSpan.FromSeconds(60), answer.Elapsed);
            Assert.IsLessThanOrEqualTo(TimeSpan.FromSeconds(61), answer.Elapsed);
            StringAssert.Contains(MessageOf(answer), "60");
        }
    }

    [TestMethod]
    public async Task TimeoutValues_AreAccepted()
    {
        ScriptedEvent[] noMatch = [Event(1, "step_started")];

        Answer tiny = await CallAsync(new EventLogBridge(noMatch), types: PlanCompleted, timeout: "0.001");
        AssertFailure(tiny, "timeout");

        Answer fractional = await CallAsync(new EventLogBridge(noMatch), types: PlanCompleted, timeout: "2.5");
        AssertFailure(fractional, "timeout");
        Assert.IsGreaterThanOrEqualTo(TimeSpan.FromSeconds(2.5), fractional.Elapsed);
        Assert.IsLessThanOrEqualTo(TimeSpan.FromSeconds(3.5), fractional.Elapsed);

        Answer longest = await CallAsync(new EventLogBridge([Event(1, "plan_completed")]), types: PlanCompleted, timeout: "240");
        AssertSuccess(longest, "matched", 1);
    }

    [TestMethod]
    public async Task InvalidTimeout_BadRequestWithoutQuery()
    {
        EventLogBridge bridge = new([Event(1, "step_started")]);

        foreach (string timeout in (string[])["\"5\"", "true", "[1]", "{\"a\":1}", "0", "-1", "240.5", "241"])
            AssertRejected(await CallAsync(bridge, timeout: timeout), bridge, timeout);
    }

    [TestMethod]
    public async Task OmittedAndNullLimit_IsOneHundred()
    {
        foreach (string? limit in (string?[])[null, "null"])
        {
            EventLogBridge bridge = new(Events("step_started", 1, 150));

            Answer answer = await CallAsync(bridge, types: PlanCompleted, limit: limit, timeout: "5");

            AssertSuccess(answer, "limit", Range(1, 100));
            Assert.AreEqual(100, bridge.Queries[0].Limit);
        }
    }

    [TestMethod]
    public async Task LimitValues_AreAccepted()
    {
        foreach (int limit in (int[])[1, 7, 500])
        {
            EventLogBridge bridge = new(Events("step_started", 1, 600));

            Answer answer = await CallAsync(bridge, types: PlanCompleted, limit: limit.ToString(), timeout: "5");

            AssertSuccess(answer, "limit", Range(1, limit));
        }
    }

    [TestMethod]
    public async Task InvalidLimit_BadRequestWithoutQuery()
    {
        EventLogBridge bridge = new([Event(1, "step_started")]);

        foreach (string limit in (string[])["\"5\"", "true", "[1]", "1.5", "0", "-1", "501"])
            AssertRejected(await CallAsync(bridge, limit: limit), bridge, limit);
    }

    [TestMethod]
    public async Task MatchedAnswer_ShapeAndLastEvent()
    {
        EventLogBridge bridge = new([Event(1, "step_started"), Event(2, "step_started"), Event(3, "plan_completed"),
            Event(4, "plan_aborted")]);

        Answer answer = await CallAsync(bridge, types: "[\"plan_completed\",\"plan_aborted\"]", limit: "10");

        AssertSuccess(answer, "matched", 1, 2, 3);
        string[] fields = [.. answer.Json["data"]!.AsObject().Select(f => f.Key).Order()];
        CollectionAssert.AreEqual((string[])["ended_by", "events", "next_since"], fields);
    }

    [TestMethod]
    public async Task MatchAppearsLater_AnswersWithinOneSecond()
    {
        EventLogBridge bridge = new([Event(1, "step_started"), Event(2, "plan_completed", at: 1.2)]);

        Answer answer = await CallAsync(bridge, types: PlanCompleted, timeout: "10");

        AssertSuccess(answer, "matched", 1, 2);
        Query first = bridge.Queries.First(q => q.MaxSeq >= 2);
        Assert.IsLessThanOrEqualTo(Second, Stopwatch.GetElapsedTime(first.EndedAt, answer.AnsweredAt));
    }

    [TestMethod]
    public async Task LimitReachedAcrossQueries_AnswersLimitWithinOneSecond()
    {
        EventLogBridge bridge = new([.. Events("step_started", 1, 3), .. Events("step_started", 4, 6, at: 0.6)]);

        Answer answer = await CallAsync(bridge, types: PlanCompleted, limit: "5", timeout: "10");

        AssertSuccess(answer, "limit", 1, 2, 3, 4, 5);
        IReadOnlyList<Query> queries = bridge.Queries;
        Assert.IsGreaterThan(1, queries.Count);
        Assert.AreEqual((0L, 5), (queries[0].Since, queries[0].Limit));
        foreach (Query query in queries.Skip(1))
            Assert.AreEqual((3L, 2), (query.Since, query.Limit));
        Assert.IsLessThanOrEqualTo(Second, Stopwatch.GetElapsedTime(queries[^1].EndedAt, answer.AnsweredAt));
    }

    [TestMethod]
    public async Task FirstMatchIsLimitthEvent_EndedByMatched()
    {
        EventLogBridge bridge = new([Event(1, "step_started"), Event(2, "step_started"), Event(3, "plan_completed")]);

        Answer answer = await CallAsync(bridge, types: PlanCompleted, limit: "3");

        AssertSuccess(answer, "matched", 1, 2, 3);
    }

    [TestMethod]
    public async Task NeverMatching_FailsTimeoutAtDeadline()
    {
        TimeSpan timeout = TimeSpan.FromSeconds(1.1);
        EventLogBridge bridge = new([Event(1, "step_started")]);

        Answer answer = await CallAsync(bridge, types: PlanCompleted, timeout: "1.1");

        AssertFailure(answer, "timeout");
        Assert.IsGreaterThanOrEqualTo(timeout, answer.Elapsed);
        Assert.IsLessThanOrEqualTo(timeout + Second, answer.Elapsed);
        foreach (Query query in bridge.Queries.Skip(1))
            Assert.IsLessThanOrEqualTo(timeout, Stopwatch.GetElapsedTime(answer.CalledAt, query.StartedAt));
    }

    [TestMethod]
    public async Task SlowQueryAcrossDeadline_FailsWithinOneSecondOfItsEnd()
    {
        EventLogBridge bridge = new([], async (query, fromScript, _) =>
        {
            if (query.Index == 1)
                await Task.Delay(TimeSpan.FromSeconds(1.5));
            return fromScript();
        });

        Answer answer = await CallAsync(bridge, timeout: "1");

        AssertFailure(answer, "timeout");
        Assert.IsGreaterThanOrEqualTo(Second, answer.Elapsed);
        Assert.HasCount(2, bridge.Queries);
        foreach (Query query in bridge.Queries.Skip(1))
            Assert.IsLessThanOrEqualTo(Second, Stopwatch.GetElapsedTime(answer.CalledAt, query.StartedAt));
        Assert.IsLessThanOrEqualTo(Second, Stopwatch.GetElapsedTime(bridge.Queries[1].EndedAt, answer.AnsweredAt));
    }

    [TestMethod]
    public async Task QueryInFlightAtDeadline_Match_Succeeds()
    {
        EventLogBridge bridge = SlowSecondQuery(Reply(1, Event(1, "plan_completed")));

        Answer answer = await CallAsync(bridge, types: PlanCompleted, timeout: "1");

        AssertSuccess(answer, "matched", 1);
        AssertAnsweredAfterSlowQuery(bridge, answer);
    }

    [TestMethod]
    public async Task QueryInFlightAtDeadline_Error_ReturnsThatError()
    {
        const string message = "Protocol mismatch: server 1, mod 2.";
        EventLogBridge bridge = SlowSecondQuery(BridgeResult.Failure("protocol_mismatch", message));

        Answer answer = await CallAsync(bridge, timeout: "1");

        AssertFailure(answer, "protocol_mismatch");
        Assert.AreEqual(message, MessageOf(answer));
        AssertAnsweredAfterSlowQuery(bridge, answer);
    }

    [TestMethod]
    [DataRow("match", null)]
    [DataRow("protocol_mismatch", "protocol_mismatch")]
    [DataRow("empty", "timeout")]
    [DataRow("busy", "timeout")]
    [DataRow("log_ends_before_since", "bad_request")]
    public async Task FirstQueryOutlastsTimeout_AnswersByItsResult(string first, string? expectedError)
    {
        BridgeResult result = first switch
        {
            "match" => Reply(1, Event(1, "plan_completed")),
            "protocol_mismatch" => BridgeResult.Failure(first, "the event query failed"),
            "busy" => Busy(),
            "log_ends_before_since" => Reply(5),
            _ => Reply(0),
        };
        EventLogBridge bridge = new([], async (_, _, _) =>
        {
            await Task.Delay(TimeSpan.FromSeconds(0.2));
            return result;
        });

        Answer answer = await CallAsync(bridge, since: first == "log_ends_before_since" ? "9" : "0", types: PlanCompleted, timeout: "0.001");

        if (expectedError is null)
            AssertSuccess(answer, "matched", 1);
        else
            AssertFailure(answer, expectedError);
        if (expectedError == "protocol_mismatch")
            Assert.AreEqual("the event query failed", MessageOf(answer));
        Assert.HasCount(1, bridge.Queries);
        Assert.IsLessThanOrEqualTo(Second, Stopwatch.GetElapsedTime(bridge.Queries[0].EndedAt, answer.AnsweredAt));
    }

    [TestMethod]
    public async Task QueryInFlightAtDeadline_LimitReached_FailsTimeout()
    {
        EventLogBridge bridge = SlowSecondQuery(Reply(3, Event(1, "step_started"), Event(2, "step_started"), Event(3, "step_started")));

        Answer answer = await CallAsync(bridge, types: PlanCompleted, limit: "3", timeout: "1");

        AssertFailure(answer, "timeout");
        AssertAnsweredAfterSlowQuery(bridge, answer);
    }

    [TestMethod]
    public async Task AccumulatedAnswer_IsOrderedCompleteAndLikeGetFlightEvents()
    {
        ScriptedEvent[] script =
        [
            Event(1, "step_started", plan: 7),
            Event(2, "logic_started"),
            Event(3, "step_started", plan: 7, at: 0.6),
            Event(4, "step_completed", plan: 7, at: 0.6),
            Event(5, "plan_completed", plan: 7, at: 1.2, withData: true),
        ];
        EventLogBridge bridge = new(script);

        Answer answer = await CallAsync(bridge, types: PlanCompleted, timeout: "10");

        AssertSuccess(answer, "matched", 1, 2, 3, 4, 5);
        JsonArray events = answer.Json["data"]!["events"]!.AsArray();
        long nextSince = answer.Json["data"]!["next_since"]!.GetValue<long>();
        CollectionAssert.AreEquivalent(script.Where(e => e.Seq > 0 && e.Seq <= nextSince).Select(e => (long)e.Seq).ToArray(),
            SeqsOf(answer));

        string readBack = await new CoreTools(bridge, null!).GetFlightEvents(since: 0, limit: 100);
        JsonArray fromGetFlightEvents = JsonNode.Parse(readBack)!["data"]!["events"]!.AsArray();
        Assert.HasCount(5, fromGetFlightEvents);
        foreach (JsonNode? evt in events)
        {
            long seq = evt!["seq"]!.GetValue<long>();
            JsonNode? same = fromGetFlightEvents.Single(e => e!["seq"]!.GetValue<long>() == seq);
            Assert.IsTrue(JsonNode.DeepEquals(evt, same), "seq " + seq);
        }
    }

    [TestMethod]
    public async Task ModBusy_KeepsWaitingUntilMatch()
    {
        EventLogBridge bridge = new([Event(1, "plan_completed")], (query, fromScript, _) =>
            Task.FromResult(query.Index == 0 ? Busy() : fromScript()));

        Answer answer = await CallAsync(bridge, types: PlanCompleted, timeout: "5");

        AssertSuccess(answer, "matched", 1);
        Assert.HasCount(2, bridge.Queries);
        Assert.IsLessThanOrEqualTo(Second, Stopwatch.GetElapsedTime(bridge.Queries[1].EndedAt, answer.AnsweredAt));
    }

    [TestMethod]
    public async Task AllBusyUntilDeadline_FailsTimeoutNotModBusy()
    {
        TimeSpan timeout = TimeSpan.FromSeconds(1.1);
        EventLogBridge bridge = new([], (_, _, _) => Task.FromResult(Busy()));

        Answer answer = await CallAsync(bridge, timeout: "1.1");

        AssertFailure(answer, "timeout");
        Assert.IsGreaterThanOrEqualTo(timeout, answer.Elapsed);
        Assert.IsLessThanOrEqualTo(timeout + Second, answer.Elapsed);
    }

    [TestMethod]
    public async Task NoListener_FailsModUnreachable()
    {
        using BridgeClient client = new(new HttpClient(), new Uri($"http://127.0.0.1:{TestServers.FreePort()}"),
            TimeSpan.FromMilliseconds(3000));
        EventLogBridge bridge = new([], (query, _, token) => client.CallAsync("core", "events", query.ToArguments(), token));

        Answer answer = await CallAsync(bridge, timeout: "10");

        AssertFailure(answer, "mod_unreachable");
        Assert.HasCount(1, bridge.Queries);
        Assert.IsLessThanOrEqualTo(Second, Stopwatch.GetElapsedTime(bridge.Queries[0].EndedAt, answer.AnsweredAt));
    }

    [TestMethod]
    [DataRow("protocol_mismatch", "Protocol mismatch: server 1, mod 2. Deploy matching builds.")]
    [DataRow("logic_not_loaded", "no mod logic is loaded")]
    public async Task ModError_ReturnsSameCodeAndMessage(string code, string message)
    {
        EventLogBridge bridge = new([], (_, _, _) => Task.FromResult(BridgeResult.Failure(code, message)));

        Answer answer = await CallAsync(bridge, timeout: "10");

        AssertFailure(answer, code);
        Assert.AreEqual(message, MessageOf(answer));
        Assert.IsLessThanOrEqualTo(Second, Stopwatch.GetElapsedTime(bridge.Queries[^1].EndedAt, answer.AnsweredAt));
    }

    [TestMethod]
    public async Task RequestTimeout_FailsModUnreachableWithoutRetry()
    {
        using SilentMod mod = new();
        using BridgeClient client = new(new HttpClient(), new Uri(mod.Url), TimeSpan.FromMilliseconds(300));
        EventLogBridge bridge = new([], (query, _, token) => client.CallAsync("core", "events", query.ToArguments(), token));

        Answer answer = await CallAsync(bridge, timeout: "10");

        AssertFailure(answer, "mod_unreachable");
        Assert.HasCount(1, bridge.Queries);
        Assert.IsLessThanOrEqualTo(Second, Stopwatch.GetElapsedTime(bridge.Queries[0].EndedAt, answer.AnsweredAt));
    }

    [TestMethod]
    public async Task LogEndsBeforeSince_FailsBadRequestWithLastSeq()
    {
        EventLogBridge bridge = new([], (_, _, _) => Task.FromResult(Reply(42)));

        Answer answer = await CallAsync(bridge, since: "100", timeout: "10");

        AssertFailure(answer, "bad_request");
        StringAssert.Contains(MessageOf(answer), "42");
        Assert.HasCount(1, bridge.Queries);
        Assert.IsLessThanOrEqualTo(Second, Stopwatch.GetElapsedTime(bridge.Queries[0].EndedAt, answer.AnsweredAt));
    }

    [TestMethod]
    public async Task Cancelled_StartsNoMoreQueries()
    {
        // Cancelled before the call.
        EventLogBridge before = new([]);
        using (CancellationTokenSource cancelled = new())
        {
            cancelled.Cancel();
            Task call = CallAsync(before, timeout: "10", cancellationToken: cancelled.Token);
            await Task.Delay(Second);
            await EndCancelledAsync(call);
        }
        Assert.IsEmpty(before.Queries);

        // Cancelled while waiting between two queries.
        EventLogBridge between = new([]);
        await AssertNoQueryAfterCancelAsync(between, TimeSpan.FromSeconds(0.6));
        Assert.IsNotEmpty(between.Queries);

        // Cancelled during a query that ignores the cancellation and ends anyway.
        EventLogBridge during = new([], async (_, fromScript, _) =>
        {
            await Task.Delay(Second);
            return fromScript();
        });
        await AssertNoQueryAfterCancelAsync(during, TimeSpan.FromSeconds(0.5));
        Assert.HasCount(1, during.Queries);

        static async Task AssertNoQueryAfterCancelAsync(EventLogBridge bridge, TimeSpan cancelAfter)
        {
            using CancellationTokenSource source = new();
            Task call = CallAsync(bridge, timeout: "10", cancellationToken: source.Token);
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
        EventLogBridge bridge = new([Event(1, "step_started", plan: 3, at: 0.5), Event(2, "plan_completed", plan: 4, at: 1.5)]);

        Task<Answer> first = CallAsync(bridge, types: "[\"step_started\"]", planId: "3", timeout: "5");
        Task<Answer> second = CallAsync(bridge, types: PlanCompleted, planId: "4", timeout: "5");
        Task<Answer> third = CallAsync(bridge, planId: "9", timeout: "1");

        AssertSuccess(await first, "matched", 1);
        AssertSuccess(await second, "matched", 1, 2);
        Answer unmatched = await third;
        AssertFailure(unmatched, "timeout");
        Assert.IsGreaterThanOrEqualTo(Second, unmatched.Elapsed);
        Assert.IsLessThanOrEqualTo(TimeSpan.FromSeconds(2), unmatched.Elapsed);
    }

    [TestMethod]
    public async Task NextQuery_WaitsAfterPreviousResult()
    {
        EventLogBridge bridge = new([], async (query, fromScript, _) =>
        {
            if (query.Index % 2 == 1)
                await Task.Delay(TimeSpan.FromMilliseconds(300));
            return fromScript();
        });

        await CallAsync(bridge, timeout: "2");

        IReadOnlyList<Query> queries = bridge.Queries;
        Assert.IsGreaterThanOrEqualTo(2, queries.Count);
        for (int i = 1; i < queries.Count; i++)
        {
            Assert.IsGreaterThanOrEqualTo(TimeSpan.FromMilliseconds(250),
                Stopwatch.GetElapsedTime(queries[i - 1].EndedAt, queries[i].StartedAt));
        }
    }

    [TestMethod]
    public async Task PlanIdOmittedOrNull_EventWithoutPlanIdMatches()
    {
        foreach (string? planId in (string?[])[null, "null"])
        {
            EventLogBridge bridge = new([Event(1, "logic_started")]);

            Answer answer = await CallAsync(bridge, planId: planId, timeout: "5");

            AssertSuccess(answer, "matched", 1);
        }
    }

    [TestMethod]
    public async Task TypesAndPlanId_BothMustMatch()
    {
        ScriptedEvent[] script =
        [
            Event(1, "plan_completed", plan: 7),
            Event(2, "plan_aborted", plan: 7, at: 0.6),
            Event(3, "plan_completed", plan: 8, at: 1.2),
        ];
        EventLogBridge bridge = new(script);

        Answer answer = await CallAsync(bridge, types: "[\"plan_completed\",\"plan_aborted\"]", planId: "8", timeout: "5");

        AssertSuccess(answer, "matched", 1, 2, 3);
        Assert.IsGreaterThanOrEqualTo(TimeSpan.FromSeconds(1.2), Stopwatch.GetElapsedTime(bridge.Origin, answer.AnsweredAt));

        Answer unmatched = await CallAsync(new EventLogBridge(script[..2]), types: "[\"plan_completed\",\"plan_aborted\"]", planId: "8",
            timeout: "1");

        AssertFailure(unmatched, "timeout");
    }

    [TestMethod]
    public async Task PlanIdOnly_AnyTypeOfThatPlanMatches()
    {
        foreach (string? types in (string?[])[null, "null", "[]"])
        {
            EventLogBridge bridge = new([Event(1, "step_started", plan: 7), Event(2, "stage_activated", plan: 7),
                Event(3, "step_started", plan: 8, at: 0.6)]);

            Answer answer = await CallAsync(bridge, types: types, planId: "8", timeout: "5");

            AssertSuccess(answer, "matched", 1, 2, 3);
            Assert.IsGreaterThanOrEqualTo(TimeSpan.FromSeconds(0.6), Stopwatch.GetElapsedTime(bridge.Origin, answer.AnsweredAt));
        }
    }

    [TestMethod]
    public async Task PlanIdGiven_EventWithoutPlanIdNeverMatches()
    {
        EventLogBridge bridge = new([Event(1, "logic_started"), Event(2, "throttle_cut"), Event(3, "action_group_changed")]);

        Answer answer = await CallAsync(bridge, types: "[\"logic_started\",\"throttle_cut\",\"action_group_changed\"]", planId: "1",
            timeout: "1.1");

        AssertFailure(answer, "timeout");
    }

    [TestMethod]
    public async Task PlanIdNotInLog_TimeoutOrLimitNotBadRequest()
    {
        ScriptedEvent[] script = [Event(1, "step_started", plan: 7), Event(2, "step_started", plan: 7)];

        Answer timedOut = await CallAsync(new EventLogBridge(script), planId: "999", timeout: "1.1");
        Answer limited = await CallAsync(new EventLogBridge(script), planId: "999", limit: "2", timeout: "5");

        AssertFailure(timedOut, "timeout");
        AssertSuccess(limited, "limit", 1, 2);
    }

    [TestMethod]
    public async Task InvalidPlanId_BadRequestWithoutQuery()
    {
        EventLogBridge bridge = new([Event(1, "step_started")]);

        foreach (string planId in (string[])["\"1\"", "true", "[1]", "{\"a\":1}", "1.5", "0", "-1"])
            AssertRejected(await CallAsync(bridge, planId: planId), bridge, planId);
    }

    [TestMethod]
    public async Task TimeoutMessage_CarriesGivenTimeout()
    {
        Answer answer = await CallAsync(new EventLogBridge([Event(1, "step_started")]), types: PlanCompleted, timeout: "1.1");

        AssertFailure(answer, "timeout");
        StringAssert.Contains(MessageOf(answer), "1.1");
    }

    [TestMethod]
    public async Task TimeoutMessage_SaysWhetherLastQueryWasBusy()
    {
        Answer allBusy = await CallAsync(new EventLogBridge([], (_, _, _) => Task.FromResult(Busy())), timeout: "0.6");
        Answer neverBusy = await CallAsync(new EventLogBridge([]), timeout: "0.6");
        Answer busyFirst = await CallAsync(new EventLogBridge([], (query, fromScript, _) =>
            Task.FromResult(query.Index == 0 ? Busy() : fromScript())), timeout: "0.6");

        AssertFailure(allBusy, "timeout");
        StringAssert.Contains(MessageOf(allBusy), "ended with mod_busy");
        Assert.IsFalse(MessageOf(allBusy).Contains("did not end", StringComparison.Ordinal));
        foreach (Answer answer in new[] { neverBusy, busyFirst })
        {
            AssertFailure(answer, "timeout");
            StringAssert.Contains(MessageOf(answer), "did not end with mod_busy");
        }
    }

    [TestMethod]
    public async Task IntegerValuedNumbers_AreAccepted()
    {
        EventLogBridge bridge = new([Event(3, "plan_completed", plan: 2)]);

        Answer answer = await CallAsync(bridge, since: "2.0", types: PlanCompleted, limit: "1e2", planId: "2.0", timeout: "5");

        AssertSuccess(answer, "matched", 3);
        Assert.AreEqual((2L, 100), (bridge.Queries[0].Since, bridge.Queries[0].Limit));
    }

    private static ScriptedEvent Event(int seq, string type, int? plan = null, double at = 0, bool withData = false)
        => new(seq, type, plan, at, withData);

    private static ScriptedEvent[] Events(string type, int from, int to, double at = 0)
        => [.. Enumerable.Range(from, to - from + 1).Select(seq => Event(seq, type, at: at))];

    private static long[] Range(int from, int to) => [.. Enumerable.Range(from, to - from + 1).Select(seq => (long)seq)];

    /// <summary>What the Mod answers to an event query: these events and the last number of its log.</summary>
    private static BridgeResult Reply(long lastSeq, params ScriptedEvent[] events)
        => BridgeResult.Success(new JsonObject
        {
            ["events"] = new JsonArray(events.Select(e => (JsonNode)e.ToNode()).ToArray()),
            ["last_seq"] = lastSeq,
        });

    private static BridgeResult Busy() => BridgeResult.Failure("mod_busy", "the game did not start the request in time");

    /// <summary>The first query finds nothing; the second takes 1.5 s and then answers <paramref name="second"/>.</summary>
    private static EventLogBridge SlowSecondQuery(BridgeResult second) => new([], async (query, fromScript, _) =>
    {
        if (query.Index == 0)
            return fromScript();
        await Task.Delay(TimeSpan.FromSeconds(1.5));
        return second;
    });

    private static void AssertAnsweredAfterSlowQuery(EventLogBridge bridge, Answer answer)
    {
        Assert.HasCount(2, bridge.Queries);
        Assert.IsGreaterThan(Second, Stopwatch.GetElapsedTime(answer.CalledAt, bridge.Queries[1].EndedAt));
        Assert.IsLessThanOrEqualTo(Second, Stopwatch.GetElapsedTime(bridge.Queries[1].EndedAt, answer.AnsweredAt));
    }

    /// <param name="since">Raw JSON of the argument; null leaves the argument out. The other arguments are the same.</param>
    private static async Task<Answer> CallAsync(IBridgeClient bridge, string? since = "0", string? types = null, string? timeout = null,
        string? limit = null, string? planId = null, CancellationToken cancellationToken = default)
    {
        long calledAt = Stopwatch.GetTimestamp();
        string text = await new WaitFlightEventsTools(bridge).WaitFlightEvents(Raw(since), Raw(types), Raw(timeout), Raw(limit),
            Raw(planId), cancellationToken: cancellationToken);
        long answeredAt = Stopwatch.GetTimestamp();
        return new Answer(JsonNode.Parse(text)!.AsObject(), calledAt, answeredAt);
    }

    private static JsonElement? Raw(string? json) => json is null ? null : JsonSerializer.Deserialize<JsonElement>(json);

    private static long[] SeqsOf(Answer answer)
        => [.. answer.Json["data"]!["events"]!.AsArray().Select(e => e!["seq"]!.GetValue<long>())];

    private static string MessageOf(Answer answer) => answer.Json["error"]!["message"]!.GetValue<string>();

    private static bool IsBadRequest(Answer answer)
        => !answer.Json["ok"]!.GetValue<bool>() && answer.Json["error"]!["code"]!.GetValue<string>() == "bad_request";

    private static void AssertSuccess(Answer answer, string endedBy, params long[] seqs)
    {
        Assert.IsTrue(answer.Json["ok"]!.GetValue<bool>(), answer.Json.ToJsonString());
        JsonObject data = answer.Json["data"]!.AsObject();
        Assert.AreEqual(endedBy, data["ended_by"]!.GetValue<string>());
        CollectionAssert.AreEqual(seqs, SeqsOf(answer));
        Assert.AreEqual(seqs[^1], data["next_since"]!.GetValue<long>());
    }

    private static void AssertFailure(Answer answer, string code)
    {
        Assert.IsFalse(answer.Json["ok"]!.GetValue<bool>(), answer.Json.ToJsonString());
        Assert.AreEqual(code, answer.Json["error"]!["code"]!.GetValue<string>());
        Assert.IsFalse(answer.Json.ContainsKey("data"));
    }

    private static void AssertRejected(Answer answer, EventLogBridge bridge, string? input = null)
    {
        Assert.IsFalse(answer.Json["ok"]!.GetValue<bool>(), input + ": " + answer.Json.ToJsonString());
        Assert.AreEqual("bad_request", answer.Json["error"]!["code"]!.GetValue<string>(), input);
        Assert.IsFalse(answer.Json.ContainsKey("data"), input);
        Assert.IsEmpty(bridge.Queries, input);
    }

    private sealed record Answer(JsonObject Json, long CalledAt, long AnsweredAt)
    {
        public TimeSpan Elapsed => Stopwatch.GetElapsedTime(CalledAt, AnsweredAt);
    }

    /// <summary>An event of the script of <see cref="EventLogBridge"/>; it shows up <paramref name="At"/> seconds after the bridge is made.</summary>
    private sealed record ScriptedEvent(int Seq, string Type, int? Plan, double At, bool WithData)
    {
        public JsonObject ToNode()
        {
            string plan = Plan is int id ? $",\"plan_id\":{id}" : "";
            string data = WithData ? ",\"data\":{\"reason\":\"done\",\"count\":2}" : "";
            return JsonNode.Parse($"{{\"seq\":{Seq},\"type\":\"{Type}\",\"ut\":{Seq * 10},\"time\":\"2026-01-01T00:00:00.0000000Z\"{plan}{data}}}")!
                .AsObject();
        }
    }

    private readonly record struct QueryRequest(int Index, long Since, int Limit)
    {
        public JsonObject ToArguments() => new() { ["since"] = Since, ["limit"] = Limit };
    }

    /// <summary>One event query: when it started and ended (<see cref="Stopwatch.GetTimestamp"/>; 0 while it has not ended), what it asked, and the highest event number it returned.</summary>
    private readonly record struct Query(long StartedAt, long EndedAt, long Since, int Limit, long MaxSeq);

    /// <summary>
    /// Answers <c>core/events</c> from a script of events (the events that have shown up by the time of the answer, numbered above
    /// the asked since, at most the asked limit) unless <paramref name="answer"/> decides the answer, and writes down every query.
    /// </summary>
    private sealed class EventLogBridge(
        IReadOnlyList<ScriptedEvent> script,
        Func<QueryRequest, Func<BridgeResult>, CancellationToken, Task<BridgeResult>>? answer = null) : IBridgeClient
    {
        private readonly Lock gate = new();
        private readonly List<Query> queries = [];

        public long Origin { get; } = Stopwatch.GetTimestamp();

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
            Assert.AreEqual("core/events", module + "/" + op);
            long since = args!["since"]!.GetValue<long>();
            int limit = args["limit"]!.GetValue<int>();
            int index;
            lock (gate)
            {
                index = queries.Count;
                queries.Add(new Query(Stopwatch.GetTimestamp(), 0, since, limit, 0));
            }

            QueryRequest request = new(index, since, limit);
            Func<BridgeResult> fromScript = () => FromScript(since, limit);
            BridgeResult result = answer is null ? fromScript() : await answer(request, fromScript, cancellationToken);

            long maxSeq = result.Ok && result.Data?["events"] is JsonArray returned
                ? returned.Select(e => e!["seq"]!.GetValue<long>()).DefaultIfEmpty(0).Max()
                : 0;
            lock (gate)
                queries[index] = queries[index] with { EndedAt = Stopwatch.GetTimestamp(), MaxSeq = maxSeq };
            return result;
        }

        public Task<BridgeResult> GetLoaderStatusAsync(CancellationToken cancellationToken = default) => throw new NotSupportedException();

        public Task<BridgeResult> ReloadModAsync(CancellationToken cancellationToken = default) => throw new NotSupportedException();

        private BridgeResult FromScript(long since, int limit)
        {
            double elapsed = Stopwatch.GetElapsedTime(Origin).TotalSeconds;
            ScriptedEvent[] appeared = [.. script.Where(e => e.At <= elapsed)];
            JsonArray events = new(appeared.Where(e => e.Seq > since).OrderBy(e => e.Seq).Take(limit).Select(e => (JsonNode)e.ToNode()).ToArray());
            return BridgeResult.Success(new JsonObject
            {
                ["events"] = events,
                ["last_seq"] = appeared.Length == 0 ? 0 : appeared.Max(e => (long)e.Seq),
            });
        }
    }

    /// <summary>Takes the connections of a Mod address and never answers them.</summary>
    private sealed class SilentMod : IDisposable
    {
        private readonly HttpListener listener = new();

        public SilentMod()
        {
            Url = $"http://127.0.0.1:{TestServers.FreePort()}";
            listener.Prefixes.Add(Url + "/");
            listener.Start();
            _ = Task.Run(async () =>
            {
                List<HttpListenerContext> held = [];
                while (listener.IsListening)
                {
                    try { held.Add(await listener.GetContextAsync()); } catch (Exception) { return; }
                }
            });
        }

        public string Url { get; }

        public void Dispose() => listener.Close();
    }
}
