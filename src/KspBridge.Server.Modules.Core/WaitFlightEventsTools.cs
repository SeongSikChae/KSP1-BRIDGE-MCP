using KspBridge.Server.Contracts;
using ModelContextProtocol;
using ModelContextProtocol.Server;
using System.ComponentModel;
using System.Diagnostics;
using System.Diagnostics.CodeAnalysis;
using System.Globalization;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace KspBridge.Server.Modules.Core
{
    [McpServerToolType]
    public sealed class WaitFlightEventsTools
    {
        private const double DefaultTimeoutSeconds = 60;
        private const double MaxTimeoutSeconds = 240;
        private const int DefaultLimit = 100;
        private const int MaxLimit = 500;

        /// <summary>Counted from the previous answer, so that a loading game does not get event requests piled up on it.</summary>
        private static readonly TimeSpan QueryInterval = TimeSpan.FromMilliseconds(250);

        private readonly IBridgeClient bridge;

        public WaitFlightEventsTools(IBridgeClient bridge) => this.bridge = bridge;

        [McpServerTool(Name = "wait_flight_events", ReadOnly = true)]
        [Description("Wait for a flight event instead of calling get_flight_events again and again. It asks the game for the events " +
                     "after seq 'since' (the events get_flight_events returns) until one matches: its type is one of 'types' " +
                     "(any type when 'types' is omitted) and, when 'plan_id' is given, its plan_id is that number (an event with " +
                     "no plan_id never matches). It answers {\"ok\":true,\"data\":{\"events\":[...],\"next_since\":<seq of the last " +
                     "event in events>,\"ended_by\":\"matched\"}}, where events lists every event after 'since' up to and " +
                     "including the first matching one. If 'limit' events came in without a match it answers with " +
                     "ended_by \"limit\" and those events instead. Pass next_since as 'since' of the next call to go on. When " +
                     "the time runs out with neither, it fails with the error code timeout (an error answer, not an ok one); " +
                     "the message gives the time waited and whether the last event query failed with mod_busy. A busy game is " +
                     "waited for; when KSP cannot be reached or another error comes back it fails at once with that error. " +
                     "Event type names come from list_event_types.")]
        public async Task<string> WaitFlightEvents(
            [Description("Return events with seq greater than this, as an integer of 0 or more. Required.")]
            JsonElement? since = null,
            [Description("Names of the event types to wait for, as an array of strings, e.g. [\"plan_completed\",\"plan_aborted\"]. " +
                         "Names are case-sensitive and come from list_event_types. Omit it, or pass null or an empty list, to wait " +
                         "for an event of any type.")]
            JsonElement? types = null,
            [Description("Seconds to wait, as a number greater than 0 and at most 240, e.g. 120. Default 60.")]
            JsonElement? timeout_s = null,
            [Description("Most events one answer holds, as an integer from 1 to 500. Default 100.")]
            JsonElement? limit = null,
            [Description("Only an event of this plan number matches, as an integer of 1 or more. Omit it, or pass null, to wait " +
                         "for an event of any plan.")]
            JsonElement? plan_id = null,
            IProgress<ProgressNotificationValue>? progress = null,
            CancellationToken cancellationToken = default)
        {
            long started = Stopwatch.GetTimestamp();
            BridgeResult result = TryReadRequest(since, types, timeout_s, limit, plan_id, out Request? request, out string? rejection)
                ? await WaitForEventsAsync(started, request, progress, cancellationToken)
                : BridgeResult.Failure("bad_request", rejection);
            return result.ToJson();
        }

        /// <summary>Reads the arguments; stops at the first one that is not acceptable and says which.</summary>
        private static bool TryReadRequest(JsonElement? since, JsonElement? types, JsonElement? timeout, JsonElement? limit,
            JsonElement? planId, [NotNullWhen(true)] out Request? request, [NotNullWhen(false)] out string? rejection)
        {
            request = null;

            if (since is not JsonElement sinceValue || !TryReadInteger(sinceValue, out long sinceSeq) || sinceSeq < 0)
            {
                rejection = "since is required and must be an integer of 0 or more";
                return false;
            }

            HashSet<string> typeNames = new(StringComparer.Ordinal);
            if (types is JsonElement typesValue && typesValue.ValueKind != JsonValueKind.Null)
            {
                if (typesValue.ValueKind != JsonValueKind.Array
                    || typesValue.EnumerateArray().Any(item => item.ValueKind != JsonValueKind.String))
                {
                    rejection = "types must be an array of event type names, as given by list_event_types";
                    return false;
                }
                foreach (JsonElement item in typesValue.EnumerateArray())
                {
                    string name = item.GetString()!;
                    if (!EventTypeItems.TypeNames.Contains(name))
                    {
                        rejection = $"types has a name that is not an event type of list_event_types: {name}";
                        return false;
                    }
                    typeNames.Add(name);
                }
            }

            double timeoutSeconds = DefaultTimeoutSeconds;
            if (timeout is JsonElement timeoutValue && timeoutValue.ValueKind != JsonValueKind.Null)
            {
                if (timeoutValue.ValueKind != JsonValueKind.Number || !timeoutValue.TryGetDouble(out timeoutSeconds)
                    || timeoutSeconds <= 0 || timeoutSeconds > MaxTimeoutSeconds)
                {
                    rejection = "timeout_s must be a number greater than 0 and at most 240";
                    return false;
                }
            }

            long limitCount = DefaultLimit;
            if (limit is JsonElement limitValue && limitValue.ValueKind != JsonValueKind.Null)
            {
                if (!TryReadInteger(limitValue, out limitCount) || limitCount < 1 || limitCount > MaxLimit)
                {
                    rejection = "limit must be an integer from 1 to 500";
                    return false;
                }
            }

            long? planNumber = null;
            if (planId is JsonElement planValue && planValue.ValueKind != JsonValueKind.Null)
            {
                if (!TryReadInteger(planValue, out long plan) || plan < 1)
                {
                    rejection = "plan_id must be an integer of 1 or more";
                    return false;
                }
                planNumber = plan;
            }

            request = new Request(sinceSeq, typeNames, timeoutSeconds, (int)limitCount, planNumber);
            rejection = null;
            return true;
        }

        /// <summary>A number with no fractional part (2.0 and 1e2 count) as an integer, held to the range of long.</summary>
        private static bool TryReadInteger(JsonElement value, out long integer)
        {
            integer = 0;
            if (value.ValueKind != JsonValueKind.Number)
                return false;
            if (value.TryGetInt64(out integer))
                return true;
            if (!value.TryGetDouble(out double number) || number != Math.Floor(number))
                return false;
            integer = number >= long.MaxValue ? long.MaxValue : number <= long.MinValue ? long.MinValue : (long)number;
            return true;
        }

        private async Task<BridgeResult> WaitForEventsAsync(long started, Request request,
            IProgress<ProgressNotificationValue>? progress, CancellationToken cancellationToken)
        {
            TimeSpan timeout = TimeSpan.FromSeconds(request.TimeoutSeconds);
            WaitProgress waitProgress = new(progress, timeout);
            List<JsonNode> received = [];
            int scanned = 0;
            bool lastQueryBusy = false;
            while (true)
            {
                cancellationToken.ThrowIfCancellationRequested();
                waitProgress.ReportIfDue(Stopwatch.GetElapsedTime(started));
                long cursor = received.Count == 0 ? request.Since : SeqOf(received[^1]);
                JsonObject arguments = new() { ["since"] = cursor, ["limit"] = request.Limit - received.Count };
                // A query already in flight is not cut off at the deadline: its answer still decides the result.
                BridgeResult reply = await bridge.CallAsync("core", "events", arguments, cancellationToken);
                TimeSpan answered = Stopwatch.GetElapsedTime(started);

                if (!reply.Ok)
                {
                    if (reply.ErrorCode != "mod_busy")
                        return reply;
                    lastQueryBusy = true;
                }
                else
                {
                    lastQueryBusy = false;
                    if (TryReadLong(reply.Data?["last_seq"], out long lastSeq) && lastSeq < request.Since)
                        return BridgeResult.Failure("bad_request",
                            $"the event log ends at seq {lastSeq}, before since {request.Since}");

                    AddNewEvents(received, reply.Data?["events"] as JsonArray, cursor, request.Limit);
                    int matched = FindMatch(received, ref scanned, request);
                    if (matched >= 0)
                        return Answer(received.GetRange(0, matched + 1), "matched");
                    if (received.Count >= request.Limit && answered < timeout)
                        return Answer(received, "limit");
                }

                TimeSpan next = answered + QueryInterval;
                await DelayUntilAsync(started, next < timeout ? next : timeout, cancellationToken);
                if (Stopwatch.GetElapsedTime(started) >= timeout)
                    return BridgeResult.Failure("timeout", string.Create(CultureInfo.InvariantCulture,
                        $"no matching event within {request.TimeoutSeconds} s; the last event query " +
                        $"{(lastQueryBusy ? "ended with" : "did not end with")} mod_busy"));
            }
        }

        /// <summary>Appends the events of the reply that come after the last one received, up to the limit.</summary>
        private static void AddNewEvents(List<JsonNode> received, JsonArray? events, long cursor, int limit)
        {
            if (events is null)
                return;
            long last = cursor;
            foreach (JsonNode? item in events)
            {
                if (received.Count >= limit)
                    return;
                if (item is null || !TryReadLong(item["seq"], out long seq) || seq <= last)
                    continue;
                received.Add(item);
                last = seq;
            }
        }

        /// <summary>The index of the first received event that matches, looking only at those not looked at before; -1 if none.</summary>
        private static int FindMatch(List<JsonNode> received, ref int scanned, Request request)
        {
            for (; scanned < received.Count; scanned++)
            {
                JsonNode evt = received[scanned];
                bool typeMatches = request.Types.Count == 0
                    || (evt["type"] is JsonValue type && type.TryGetValue(out string? name) && request.Types.Contains(name));
                bool planMatches = request.PlanId is not long wanted
                    || (TryReadLong(evt["plan_id"], out long plan) && plan == wanted);
                if (typeMatches && planMatches)
                    return scanned;
            }
            return -1;
        }

        /// <summary>The events are copied into the answer: the ones received still belong to the reply they came in.</summary>
        private static BridgeResult Answer(List<JsonNode> events, string endedBy)
        {
            JsonArray copied = new();
            foreach (JsonNode evt in events)
                copied.Add(evt.DeepClone());
            return BridgeResult.Success(new JsonObject
            {
                ["events"] = copied,
                ["next_since"] = SeqOf(events[^1]),
                ["ended_by"] = endedBy,
            });
        }

        private static long SeqOf(JsonNode evt) => TryReadLong(evt["seq"], out long seq) ? seq : 0;

        private static bool TryReadLong(JsonNode? node, out long value)
        {
            value = 0;
            if (node is not JsonValue number)
                return false;
            if (number.TryGetValue(out value))
                return true;
            if (!number.TryGetValue(out int small))
                return false;
            value = small;
            return true;
        }

        /// <summary>Returns once <paramref name="due"/> has passed since <paramref name="started"/>.</summary>
        private static async Task DelayUntilAsync(long started, TimeSpan due, CancellationToken cancellationToken)
        {
            // Task.Delay can end slightly before the requested time, so the remaining time is checked again after it.
            TimeSpan remaining;
            while ((remaining = due - Stopwatch.GetElapsedTime(started)) > TimeSpan.Zero)
                await Task.Delay((int)Math.Ceiling(remaining.TotalMilliseconds), cancellationToken);
        }

        private sealed record Request(long Since, IReadOnlySet<string> Types, double TimeoutSeconds, int Limit, long? PlanId);
    }
}
