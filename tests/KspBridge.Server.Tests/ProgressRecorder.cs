using ModelContextProtocol;
using System.Collections.Concurrent;

namespace KspBridge.Server.Tests;

/// <summary>Keeps the progress notifications in the order they arrive.</summary>
internal sealed class ProgressRecorder : IProgress<ProgressNotificationValue>
{
    private readonly ConcurrentQueue<ProgressNotificationValue> reports = new();

    public ProgressNotificationValue[] Reports => [.. reports];

    public void Report(ProgressNotificationValue value) => reports.Enqueue(value);
}
