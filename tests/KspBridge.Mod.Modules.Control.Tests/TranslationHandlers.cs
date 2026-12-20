using System.Linq;

namespace KspBridge.Mod.Modules.Control.Tests
{
    /// <summary>Reads which translation callbacks hang on a vessel's OnFlyByWire (a new Vessel already has one callback of its own).</summary>
    internal static class TranslationHandlers
    {
        public static int Count(Vessel vessel)
            => vessel.OnFlyByWire == null ? 0 : vessel.OnFlyByWire.GetInvocationList().Count(d => d.Target is TranslationSession);

        public static bool Has(Vessel vessel, TranslationSession session)
            => vessel.OnFlyByWire != null && vessel.OnFlyByWire.GetInvocationList().Any(d => ReferenceEquals(d.Target, session));

        public static FlightCtrlState StateFilledWith(float value)
        {
            FlightCtrlState state = new FlightCtrlState(new float[0]);
            state.X = value;
            state.Y = value;
            state.Z = value;
            return state;
        }
    }
}
