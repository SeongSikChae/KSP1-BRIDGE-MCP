using KspBridge.Mod.Core;
using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Condition
{
    /// <summary>
    /// Ends one plan when its vessel is destroyed (always) or loses a part (abort_on.part_loss, on by default): a part explodes, or
    /// a joint breaks under force. Staging and undocking raise neither event. What LossEvents passes on is only collected here;
    /// Check, on the Coordinator's next judgement, records parts_lost and reports the trip.
    /// </summary>
    internal sealed class LossGuard : IPlanGuard
    {
        internal static readonly IReadOnlyList<GuardOption> Keys = new[] { new GuardOption(EndReasons.PartLoss, true) };

        private readonly LossEvents source;
        private readonly EventLog events;
        private readonly Func<object> ownVessel;
        private readonly LossLog log = new LossLog();
        private int planId;
        private string failure;

        public LossGuard(LossEvents source, EventLog events, Func<object> ownVessel)
        {
            this.source = source;
            this.events = events;
            this.ownVessel = ownVessel;
        }

        public IReadOnlyList<GuardOption> Options => Keys;

        public int Priority => 0;

        public void Start(int plan)
        {
            planId = plan;
            failure = null;
            log.Start();
            source.Add(this);
        }

        public GuardTrip Check(Func<string, bool> enabled)
        {
            LossReport report = TakeAndRecord();
            if (report.VesselDestroyed)
                return new GuardTrip(EndReasons.VesselDestroyed, report.Describe());
            if (report.Losses.Count > 0 && enabled(EndReasons.PartLoss))
                return new GuardTrip(EndReasons.PartLoss, report.Describe());
            if (failure != null)
            {
                string message = failure;
                failure = null;
                throw new InvalidOperationException(message);
            }
            return null;
        }

        public void Stop()
        {
            try
            {
                TakeAndRecord();
            }
            finally
            {
                source.Remove(this);
                log.Stop();
                failure = null;
            }
        }

        /// <summary>Counts the part when it belongs to the plan's vessel now; one that came off earlier belongs to another vessel.</summary>
        public void PartLost(object vessel, int part, string name, string kind)
        {
            if (IsOwn(vessel))
                log.Add(part, name, kind);
        }

        /// <summary>Kept for every part; only the causes of counted parts show in the report.</summary>
        public void Cause(int part, string cause) => log.AddCause(part, cause);

        public void VesselDestroyed(object vessel)
        {
            if (IsOwn(vessel))
                log.AddVesselDestroyed();
        }

        /// <summary>Makes the next Check throw <paramref name="message"/>.</summary>
        public void Fail(string message) => failure = failure ?? message;

        private LossReport TakeAndRecord()
        {
            LossReport report = log.Take();
            if (report.Losses.Count > 0)
                events.Add("parts_lost", planId, report.ToEvent());
            return report;
        }

        // Compared by reference, because Unity calls a destroyed object equal to null.
        private bool IsOwn(object vessel) => vessel != null && ReferenceEquals(vessel, ownVessel());
    }
}
