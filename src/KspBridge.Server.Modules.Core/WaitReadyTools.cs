using KspBridge.Server.Contracts;
using ModelContextProtocol;
using ModelContextProtocol.Server;
using System.ComponentModel;
using System.Diagnostics;
using System.Globalization;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace KspBridge.Server.Modules.Core
{
    [McpServerToolType]
    public sealed class WaitReadyTools
    {
        private const double DefaultTimeoutSeconds = 60;
        private const double MaxTimeoutSeconds = 300;

        /// <summary>Counted from the previous answer, so that a loading game does not get status requests piled up on it.</summary>
        private static readonly TimeSpan PollInterval = TimeSpan.FromMilliseconds(250);

        private readonly IBridgeClient bridge;

        public WaitReadyTools(IBridgeClient bridge) => this.bridge = bridge;

        [McpServerTool(Name = "wait_ready", ReadOnly = true, Idempotent = true)]
        [Description("Wait until the game is ready to take requests, e.g. after changing the scene: call this once instead of " +
                     "calling get_status again and again. It answers {\"ok\":true,\"data\":{\"scene\":\"FLIGHT\",\"ready\":true," +
                     "\"waited_s\":3.2}} as soon as the current scene, whichever it is, is ready. When the time runs out it fails " +
                     "with not_ready; the message gives the last seen scene and why it was not ready. A busy game is waited " +
                     "for; when KSP cannot be reached or another error comes back it fails at once with that error.")]
        public async Task<string> WaitReady(
            [Description("Seconds to wait, as a number greater than 0 and at most 300, e.g. 120. Default 60.")]
            JsonElement? timeout_s = null,
            IProgress<ProgressNotificationValue>? progress = null,
            CancellationToken cancellationToken = default)
        {
            long started = Stopwatch.GetTimestamp();
            TimeSpan? timeout = ReadTimeout(timeout_s);
            BridgeResult result = timeout is TimeSpan limit
                ? await PollUntilReadyAsync(started, limit, progress, cancellationToken)
                : BridgeResult.Failure("bad_request", "timeout_s must be a number greater than 0 and at most 300");
            return result.ToJson();
        }

        /// <summary>The time to wait, or null when the argument is not acceptable.</summary>
        private static TimeSpan? ReadTimeout(JsonElement? argument)
        {
            if (argument is not JsonElement value || value.ValueKind == JsonValueKind.Null)
                return TimeSpan.FromSeconds(DefaultTimeoutSeconds);
            return value.ValueKind == JsonValueKind.Number && value.TryGetDouble(out double seconds)
                && seconds > 0 && seconds <= MaxTimeoutSeconds
                ? TimeSpan.FromSeconds(seconds)
                : null;
        }

        private async Task<BridgeResult> PollUntilReadyAsync(long started, TimeSpan timeout,
            IProgress<ProgressNotificationValue>? progress, CancellationToken cancellationToken)
        {
            WaitProgress waitProgress = new(progress, timeout);
            string? scene = null;
            while (true)
            {
                cancellationToken.ThrowIfCancellationRequested();
                waitProgress.ReportIfDue(Stopwatch.GetElapsedTime(started));
                // A query already in flight is not cut off at the deadline: its answer still decides the result.
                BridgeResult status = await bridge.CallAsync("core", "status", null, cancellationToken);
                TimeSpan answered = Stopwatch.GetElapsedTime(started);

                string? reason;
                if (status.Ok)
                {
                    scene = status.Data!["scene"]!.GetValue<string>();
                    if (status.Data["ready"]!.GetValue<bool>())
                        return BridgeResult.Success(new JsonObject
                        {
                            ["scene"] = scene,
                            ["ready"] = true,
                            ["waited_s"] = answered.TotalSeconds,
                        });
                    reason = status.Data["not_ready_reason"]?.GetValue<string>();
                }
                else if (status.ErrorCode == "mod_busy")
                    reason = status.ErrorCode;
                else
                    return status;

                TimeSpan next = answered + PollInterval;
                await DelayUntilAsync(started, next < timeout ? next : timeout, cancellationToken);
                if (Stopwatch.GetElapsedTime(started) >= timeout)
                    return BridgeResult.Failure("not_ready", string.Create(CultureInfo.InvariantCulture,
                        $"the game was not ready within {timeout.TotalSeconds} s; last scene: {scene ?? "unknown"}; reason: {reason}"));
            }
        }

        /// <summary>Returns once <paramref name="due"/> has passed since <paramref name="started"/>.</summary>
        private static async Task DelayUntilAsync(long started, TimeSpan due, CancellationToken cancellationToken)
        {
            // Task.Delay can end slightly before the requested time, so the remaining time is checked again after it.
            TimeSpan remaining;
            while ((remaining = due - Stopwatch.GetElapsedTime(started)) > TimeSpan.Zero)
                await Task.Delay((int)Math.Ceiling(remaining.TotalMilliseconds), cancellationToken);
        }
    }
}
