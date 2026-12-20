using System;

namespace KspBridge.Mod.Modules.Control
{
    /// <summary>The names set_sas answers for the reference, the game's speed display mode.</summary>
    internal static class SasReferenceNames
    {
        public static string NameOf(FlightGlobals.SpeedDisplayModes mode)
        {
            switch (mode)
            {
                case FlightGlobals.SpeedDisplayModes.Orbit: return "orbit";
                case FlightGlobals.SpeedDisplayModes.Surface: return "surface";
                case FlightGlobals.SpeedDisplayModes.Target: return "target";
                default: throw new ArgumentOutOfRangeException(nameof(mode), mode, "unknown speed display mode");
            }
        }
    }
}
