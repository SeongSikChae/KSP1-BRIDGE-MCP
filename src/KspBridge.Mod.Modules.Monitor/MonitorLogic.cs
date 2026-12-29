using KspBridge.Mod.Core;
using KspBridge.Mod.Modules.Flight;
using System;
using System.Collections.Generic;
using System.Globalization;

namespace KspBridge.Mod.Modules.Monitor
{
    /// <summary>One monitor event to record: its type and the data the event carries.</summary>
    internal sealed class MonitorEvent
    {
        public MonitorEvent(string type, Dictionary<string, object> data)
        {
            Type = type;
            Data = data;
        }

        public string Type { get; }
        public Dictionary<string, object> Data { get; }
    }

    /// <summary>What one judged frame leaves behind: the events to record and the trip that ends the plan (null for none).</summary>
    internal readonly struct MonitorVerdict
    {
        private static readonly IReadOnlyList<MonitorEvent> NoEvents = new MonitorEvent[0];

        public MonitorVerdict(IReadOnlyList<MonitorEvent> events, GuardTrip trip)
        {
            Events = events;
            Trip = trip;
        }

        /// <summary>Nothing to record, no trip. Shared, so a frame without events allocates nothing.</summary>
        public static MonitorVerdict None => new MonitorVerdict(NoEvents, null);

        public IReadOnlyList<MonitorEvent> Events { get; }
        public GuardTrip Trip { get; }
    }

    /// <summary>
    /// The monitor states (per part overheat, tumbling, flipping) and the judgement of one frame (pure). It is the only owner of
    /// those states.
    /// </summary>
    internal sealed class MonitorLogic
    {
        public const string OverheatWarning = "overheat_warning";
        public const string OverheatCritical = "overheat_critical";
        public const string TumbleWarning = "tumble_warning";
        public const string FlipWarning = "flip_warning";

        public const string OverheatKey = "overheat";
        public const string TumbleKey = "tumble";
        public const string FlipKey = "flip";

        private const string Enter = "enter";
        private const string Exit = "exit";

        private const double WarningEnterRatio = 0.8;
        private const double WarningExitRatio = 0.78;
        private const double CriticalEnterRatio = 0.95;
        private const double CriticalExitRatio = 0.93;

        private const double TumbleRateDps = 90;
        private const double TumbleHoldS = 0.5;

        private const double FlipAoaDeg = 30;
        private const double FlipMinQKpa = 2;
        private const double FlipHoldS = 1;

        private readonly Dictionary<uint, PartState> parts = new Dictionary<uint, PartState>();
        private readonly List<uint> gone = new List<uint>();
        private readonly Switch tumble = new Switch();
        private readonly Switch flip = new Switch();
        private int frameStamp;

        /// <summary>Forgets every state and every running count without any exit event.</summary>
        public void Reset()
        {
            parts.Clear();
            tumble.Clear();
            flip.Clear();
        }

        /// <param name="frame">The frame to judge; null when this is not a judging frame (the plan's vessel is gone).</param>
        /// <param name="enabled">Tells whether the plan turned an abort_on key on.</param>
        public MonitorVerdict Judge(MonitorFrame frame, Func<string, bool> enabled)
        {
            if (frame == null)
            {
                tumble.ClearCount();
                flip.ClearCount();
                return MonitorVerdict.None;
            }
            if (frame.OnRails)
            {
                Reset();
                return MonitorVerdict.None;
            }

            List<MonitorEvent> events = null;
            Entered critical = JudgeParts(frame, ref events);

            bool tumbleEntered = false;
            if (tumble.Update(frame.AngularRateDps >= TumbleRateDps, frame.Ut, TumbleHoldS))
            {
                tumbleEntered = tumble.Active;
                Add(ref events, TumbleWarning, new Dictionary<string, object>
                {
                    ["phase"] = tumble.Active ? Enter : Exit,
                    ["angular_rate_dps"] = frame.AngularRateDps,
                });
            }

            bool flipEntered = false;
            bool judgedForAoa = frame.ThrustKn > 0 && frame.QKpa >= FlipMinQKpa && frame.AoaDeg.HasValue;
            if (flip.Update(judgedForAoa && frame.AoaDeg.Value >= FlipAoaDeg, frame.Ut, FlipHoldS))
            {
                flipEntered = flip.Active;
                Add(ref events, FlipWarning, new Dictionary<string, object>
                {
                    ["phase"] = flip.Active ? Enter : Exit,
                    ["aoa_deg"] = frame.AoaDeg.HasValue ? (object)frame.AoaDeg.Value : null,
                    ["q_kpa"] = frame.QKpa,
                    ["thrust_kn"] = frame.ThrustKn,
                });
            }

            GuardTrip trip = null;
            if (critical.Any && enabled(OverheatKey))
                trip = new GuardTrip(OverheatKey, "part " + critical.Name + " (part_id " + critical.Id.ToString(CultureInfo.InvariantCulture)
                    + ") temperature ratio " + Number(critical.Ratio) + " (" + critical.Side + ")");
            else if (tumbleEntered && enabled(TumbleKey))
                trip = new GuardTrip(TumbleKey, "angular rate " + Number(frame.AngularRateDps) + " deg/s");
            else if (flipEntered && enabled(FlipKey))
                trip = new GuardTrip(FlipKey, "angle of attack " + Number(frame.AoaDeg.Value) + " deg, dynamic pressure "
                    + Number(frame.QKpa) + " kPa, thrust " + Number(frame.ThrustKn) + " kN");

            return events == null ? MonitorVerdict.None : new MonitorVerdict(events, trip);
        }

        /// <summary>Judges every part's warning and critical state, and returns the hottest part that entered critical on this frame.</summary>
        private Entered JudgeParts(MonitorFrame frame, ref List<MonitorEvent> events)
        {
            frameStamp++;
            Entered critical = default;
            IReadOnlyList<PartTemperatures> list = frame.Parts;
            for (int i = 0; i < list.Count; i++)
            {
                PartTemperatures part = list[i];
                parts.TryGetValue(part.Id, out PartState state);
                if (state != null)
                    state.Stamp = frameStamp;

                TemperatureRatio? ratio = part.Ratio;
                if (!ratio.HasValue)
                    continue;
                double value = ratio.Value.Value;
                string side = ratio.Value.Skin ? "skin" : "internal";

                bool warning = state != null && state.Warning;
                bool nowWarning = warning ? !(value < WarningExitRatio) : value >= WarningEnterRatio;
                if (nowWarning != warning)
                    Add(ref events, OverheatWarning, OverheatData(nowWarning, part, value, side));

                bool wasCritical = state != null && state.Critical;
                bool nowCritical = wasCritical ? !(value < CriticalExitRatio) : value >= CriticalEnterRatio;
                if (nowCritical != wasCritical)
                {
                    Add(ref events, OverheatCritical, OverheatData(nowCritical, part, value, side));
                    if (nowCritical && (!critical.Any || value > critical.Ratio))
                        critical = new Entered(part.Name, part.Id, value, side);
                }

                if (nowWarning || nowCritical)
                {
                    if (state == null)
                    {
                        state = new PartState { Stamp = frameStamp };
                        parts[part.Id] = state;
                    }
                    state.Warning = nowWarning;
                    state.Critical = nowCritical;
                }
                else if (state != null)
                {
                    parts.Remove(part.Id);
                }
            }

            ForgetGoneParts();
            return critical;
        }

        /// <summary>A part that left the vessel is forgotten without an exit event.</summary>
        private void ForgetGoneParts()
        {
            if (parts.Count == 0)
                return;
            gone.Clear();
            foreach (KeyValuePair<uint, PartState> pair in parts)
            {
                if (pair.Value.Stamp != frameStamp)
                    gone.Add(pair.Key);
            }
            for (int i = 0; i < gone.Count; i++)
                parts.Remove(gone[i]);
        }

        private static Dictionary<string, object> OverheatData(bool entering, PartTemperatures part, double ratio, string side)
            => new Dictionary<string, object>
            {
                ["phase"] = entering ? Enter : Exit,
                ["part"] = part.Name,
                ["part_id"] = part.Id,
                ["ratio"] = ratio,
                ["side"] = side,
            };

        private static void Add(ref List<MonitorEvent> events, string type, Dictionary<string, object> data)
        {
            if (events == null)
                events = new List<MonitorEvent>();
            events.Add(new MonitorEvent(type, data));
        }

        /// <summary>The text of a number is the same as the one the event carries.</summary>
        private static string Number(double value) => value.ToString("R", CultureInfo.InvariantCulture);

        private sealed class PartState
        {
            public bool Warning;
            public bool Critical;
            public int Stamp;
        }

        /// <summary>The part with the highest ratio among those that entered the critical state on one frame.</summary>
        private readonly struct Entered
        {
            public Entered(string name, uint id, double ratio, string side)
            {
                Any = true;
                Name = name;
                Id = id;
                Ratio = ratio;
                Side = side;
            }

            public bool Any { get; }
            public string Name { get; }
            public uint Id { get; }
            public double Ratio { get; }
            public string Side { get; }
        }

        /// <summary>
        /// A state that turns on after its condition has held for a time and off after the opposite has held for the same time,
        /// counted in game time.
        /// </summary>
        private sealed class Switch
        {
            private double? oppositeSince;

            public bool Active { get; private set; }

            public void Clear()
            {
                Active = false;
                oppositeSince = null;
            }

            public void ClearCount() => oppositeSince = null;

            /// <summary>True when <see cref="Active"/> changed on this frame.</summary>
            public bool Update(bool exceeds, double ut, double holdS)
            {
                bool opposite = Active ? !exceeds : exceeds;
                if (!opposite)
                {
                    oppositeSince = null;
                    return false;
                }
                if (!oppositeSince.HasValue)
                    oppositeSince = ut;
                if (ut - oppositeSince.Value < holdS)
                    return false;
                Active = !Active;
                oppositeSince = null;
                return true;
            }
        }
    }
}
