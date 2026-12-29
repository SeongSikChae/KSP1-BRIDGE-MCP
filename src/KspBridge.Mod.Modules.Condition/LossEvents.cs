using KspBridge.Mod.Core;
using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Condition
{
    /// <summary>
    /// The one subscription to the game's loss events: reads what the game says and passes it to the loss guards of the running
    /// plans.
    /// </summary>
    internal sealed class LossEvents
    {
        private readonly List<LossGuard> guards = new List<LossGuard>();

        public void Subscribe(Subscriptions subscriptions)
        {
            subscriptions.Add(GameEvents.onPartWillDie, OnPartWillDie);
            subscriptions.Add(GameEvents.onJointBreak, OnJointBreak);
            subscriptions.Add(GameEvents.onVesselWillDestroy, OnVesselWillDestroy);
            subscriptions.Add(GameEvents.onCrash, OnCrash);
            subscriptions.Add(GameEvents.onCollision, OnCollision);
            subscriptions.Add(GameEvents.onCrashSplashdown, OnCrashSplashdown);
            subscriptions.Add(GameEvents.onOverheat, OnOverheat);
            subscriptions.Add(GameEvents.onOverG, OnOverG);
            subscriptions.Add(GameEvents.onOverPressure, OnOverPressure);
        }

        public void Add(LossGuard guard) => guards.Add(guard);

        public void Remove(LossGuard guard) => guards.Remove(guard);

        public void PartLost(object vessel, int part, string name, string kind)
        {
            foreach (LossGuard guard in guards)
                guard.PartLost(vessel, part, name, kind);
        }

        public void Cause(int part, string cause)
        {
            foreach (LossGuard guard in guards)
                guard.Cause(part, cause);
        }

        public void VesselDestroyed(object vessel)
        {
            foreach (LossGuard guard in guards)
                guard.VesselDestroyed(vessel);
        }

        private void OnPartWillDie(Part part) => Relay(() => Lost(part, Loss.Exploded));

        private void OnJointBreak(EventReport report) => Relay(() => Lost(report.origin, Loss.BrokeOff));

        private void OnVesselWillDestroy(Vessel destroyed) => Relay(() => VesselDestroyed(destroyed));

        private void OnCrash(EventReport report) => RelayCause(report, "crash");

        private void OnCollision(EventReport report) => RelayCause(report, "collision");

        private void OnCrashSplashdown(EventReport report) => RelayCause(report, "crash_splashdown");

        private void OnOverheat(EventReport report) => RelayCause(report, "overheat");

        private void OnOverG(EventReport report) => RelayCause(report, "over_g");

        private void OnOverPressure(EventReport report) => RelayCause(report, "over_pressure");

        private void Lost(Part part, string kind)
        {
            if (!ReferenceEquals(part, null))
                PartLost(part.vessel, part.GetInstanceID(), part.partInfo != null ? part.partInfo.name : null, kind);
        }

        private void RelayCause(EventReport report, string cause) => Relay(() =>
        {
            if (!ReferenceEquals(report.origin, null))
                Cause(report.origin.GetInstanceID(), cause);
        });

        /// <summary>Never throws into the game's event; a failure reaches every guard, which reports it on its next Check.</summary>
        private void Relay(Action read)
        {
            try
            {
                read();
            }
            catch (Exception ex)
            {
                string message = ex.GetType().Name + ": " + ex.Message;
                foreach (LossGuard guard in guards)
                    guard.Fail(message);
            }
        }
    }
}
