using KspBridge.Mod.Modules.Target;
using System;

namespace KspBridge.Mod.Modules.Maneuver
{
    /// <summary>Whether an orbit stays high enough between two times, without the game.</summary>
    internal static class RendezvousPath
    {
        /// <param name="floorRadiusM">The distance from the body's centre the orbit must not go below.</param>
        public static bool Holds(OrbitTrack orbit, double fromUt, double toUt, double floorRadiusM)
        {
            if (orbit.PeriapsisRadiusM >= floorRadiusM)
                return true;
            // The distance has its only minima at the periapsis, so without one inside the ends are the lowest points.
            double periapsisUt = orbit.PeriodS is double period
                ? orbit.PeriapsisUt + Math.Ceiling((fromUt - orbit.PeriapsisUt) / period) * period
                : orbit.PeriapsisUt;
            if (periapsisUt >= fromUt && periapsisUt <= toUt)
                return false;
            return orbit.StateAt(fromUt).Position.Length >= floorRadiusM && orbit.StateAt(toUt).Position.Length >= floorRadiusM;
        }
    }
}
