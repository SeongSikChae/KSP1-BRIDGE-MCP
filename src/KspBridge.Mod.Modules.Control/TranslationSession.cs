using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Control
{
    /// <summary>
    /// One translation: while the game time is before its end, the control callback it hangs on a vessel's OnFlyByWire puts the
    /// translation on the control state axes; from the end on it leaves the state alone and takes itself off.
    /// </summary>
    internal sealed class TranslationSession
    {
        private readonly Vessel vessel;
        private readonly Func<double> clock;

        public TranslationSession(Vessel vessel, TranslationInput input, double endUt, Func<double> clock)
        {
            this.vessel = vessel;
            Input = input;
            EndUt = endUt;
            this.clock = clock;
        }

        public TranslationInput Input { get; }

        public double EndUt { get; }

        /// <summary>True once the callback is taken off the vessel.</summary>
        public bool Released { get; private set; }

        /// <summary>Hangs the callback on the vessel.</summary>
        public void Attach() => vessel.OnFlyByWire += Fly;

        /// <summary>Takes the callback off the vessel; does nothing when it is already off.</summary>
        public void Release()
        {
            if (Released)
                return;
            Released = true;
            try
            {
                vessel.OnFlyByWire -= Fly;
            }
            catch (Exception)
            {
                // vessel already destroyed
            }
        }

        public Dictionary<string, object> Describe() => new Dictionary<string, object>
        {
            ["x"] = Input.X,
            ["y"] = Input.Y,
            ["z"] = Input.Z,
            ["duration_s"] = Input.DurationS,
            ["end_ut"] = EndUt,
        };

        private void Fly(FlightCtrlState state)
        {
            if (clock() >= EndUt)
            {
                Release();
                return;
            }

            // The game's X and Z axes are the opposite of the translation's x (right) and z (forward); Y is the same.
            state.X = (float)-Input.X;
            state.Y = (float)Input.Y;
            state.Z = (float)-Input.Z;
        }
    }
}
