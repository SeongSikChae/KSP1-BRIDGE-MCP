using KspBridge.Mod.Core;
using KspBridge.Mod.Modules.Flight;
using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Monitor
{
    /// <summary>
    /// Records the event touchdown on the first frame of a running plan where the plan's vessel goes from an airborne situation to
    /// a grounded one. It never ends the plan. Registered with priority 0; the events are recorded in Check, before the core
    /// records the plan's end.
    /// </summary>
    internal sealed class TouchdownGuard : IPlanGuard
    {
        internal static readonly IReadOnlyList<GuardOption> NoOptions = new GuardOption[0];

        private readonly EventLog events;
        private readonly Func<TouchdownFrame> read;
        private readonly TouchdownRule rule = new TouchdownRule();
        private int planId;

        public TouchdownGuard(EventLog events, Func<TouchdownFrame> read)
        {
            this.events = events;
            this.read = read;
        }

        public IReadOnlyList<GuardOption> Options => NoOptions;

        public int Priority => 0;

        public void Start(int planId)
        {
            this.planId = planId;
            rule.Reset();
        }

        public GuardTrip Check(Func<string, bool> enabled)
        {
            TouchdownFrame frame = read();
            if (frame != null && rule.Judge(frame.Situation))
                events.Add("touchdown", planId, TouchdownData(frame));
            return null;
        }

        public void Stop() => rule.Reset();

        private static Dictionary<string, object> TouchdownData(TouchdownFrame frame) => new Dictionary<string, object>
        {
            ["situation"] = frame.Situation,
            ["body"] = frame.Body,
            ["latitude_deg"] = frame.LatitudeDeg,
            ["longitude_deg"] = FlightReport.NormalizeLongitude(frame.LongitudeDeg),
            ["surface_mps"] = frame.SurfaceMps,
            ["vertical_mps"] = frame.VerticalMps,
        };
    }
}
