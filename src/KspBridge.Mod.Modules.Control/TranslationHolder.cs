using KspBridge.Mod.Core;
using System;

namespace KspBridge.Mod.Modules.Control
{
    /// <summary>The one translation that may run: owns its start and stop, and cleans up one whose time has ended.</summary>
    internal sealed class TranslationHolder
    {
        private readonly Func<double> clock;
        private TranslationSession current;

        public TranslationHolder(Func<double> clock) => this.clock = clock;

        /// <summary>The running translation at <paramref name="ut"/>; one that has ended by then is stopped first and gives null.</summary>
        public TranslationSession Current(double ut)
        {
            if (current != null && (current.Released || ut >= current.EndUt))
                Stop();
            return current;
        }

        public bool IsActive(double ut) => Current(ut) != null;

        /// <summary>Stops the translation in effect and starts a new one on <paramref name="vessel"/>.</summary>
        public TranslationSession Start(Vessel vessel, TranslationInput input, double endUt)
        {
            Stop();
            TranslationSession session = new TranslationSession(vessel, input, endUt, clock);
            session.Attach();
            current = session;
            return session;
        }

        /// <summary>Takes the translation in effect off its vessel; does nothing when there is none.</summary>
        public void Stop()
        {
            TranslationSession session = current;
            current = null;
            session?.Release();
        }

        /// <summary>Stops the translation when a scene load is requested (also a new flight) or the active vessel changes, and when the generation stops.</summary>
        public void StopOnGameChanges(Subscriptions subscriptions)
        {
            subscriptions.Add(GameEvents.onGameSceneLoadRequested, _ => Stop());
            subscriptions.Add(GameEvents.onVesselChange, _ => Stop());
            subscriptions.Add(Stop);
        }
    }
}
