using KspBridge.Mod.Core;
using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Monitor
{
    /// <summary>
    /// Watches one plan's vessel on every physics frame while the plan runs: records overheating, tumbling and flipping as events,
    /// and ends the plan on them when the plan's abort_on turns the key on. Priority 0 and registered after the condition module, so
    /// vessel destruction and part loss come first and no thrust comes after it.
    /// </summary>
    internal sealed class MonitorGuard : IPlanGuard
    {
        internal static readonly IReadOnlyList<GuardOption> Keys = new[]
        {
            new GuardOption(MonitorLogic.OverheatKey, true),
            new GuardOption(MonitorLogic.TumbleKey, false),
            new GuardOption(MonitorLogic.FlipKey, false),
        };

        private readonly EventLog events;
        private readonly Func<MonitorFrame> read;
        private readonly MonitorLogic logic = new MonitorLogic();
        private int planId;

        public MonitorGuard(EventLog events, Func<MonitorFrame> read)
        {
            this.events = events;
            this.read = read;
        }

        public IReadOnlyList<GuardOption> Options => Keys;

        public int Priority => 0;

        public void Start(int planId)
        {
            this.planId = planId;
            logic.Reset();
        }

        /// <summary>The events are recorded here, before the core records the plan's end.</summary>
        public GuardTrip Check(Func<string, bool> enabled)
        {
            MonitorVerdict verdict = logic.Judge(read(), enabled);
            for (int i = 0; i < verdict.Events.Count; i++)
                events.Add(verdict.Events[i].Type, planId, verdict.Events[i].Data);
            return verdict.Trip;
        }

        public void Stop() => logic.Reset();
    }
}
