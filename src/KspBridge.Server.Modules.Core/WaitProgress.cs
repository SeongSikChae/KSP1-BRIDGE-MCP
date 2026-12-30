using ModelContextProtocol;

namespace KspBridge.Server.Modules.Core
{
    /// <summary>
    /// Progress notifications of one waiting tool call. The server sends nothing, not even the response headers, until the
    /// first message of the call, and MCP clients drop a request that stays silent (Claude Code: 60 s before the response
    /// starts, then 5 min between messages).
    /// </summary>
    internal sealed class WaitProgress
    {
        private static readonly TimeSpan Interval = TimeSpan.FromSeconds(20);

        private readonly IProgress<ProgressNotificationValue>? progress;
        private readonly TimeSpan timeout;
        private TimeSpan nextDue = TimeSpan.Zero;

        public WaitProgress(IProgress<ProgressNotificationValue>? progress, TimeSpan timeout)
        {
            this.progress = progress;
            this.timeout = timeout;
        }

        /// <summary>Reports the time waited on the first call, and then once <see cref="Interval"/> has passed since the last report.</summary>
        public void ReportIfDue(TimeSpan elapsed)
        {
            if (elapsed < nextDue)
                return;
            nextDue = elapsed + Interval;
            progress?.Report(new ProgressNotificationValue
            {
                Progress = (float)elapsed.TotalSeconds,
                Total = (float)timeout.TotalSeconds,
            });
        }
    }
}
