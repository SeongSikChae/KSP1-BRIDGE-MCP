using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Tower
{
    /// <summary>Judges what a tower measured against the catch limits (pure).</summary>
    internal static class TowerJudgment
    {
        /// <summary>The height is in the height range and nothing else is over its limit; the boundaries are within.</summary>
        public static bool IsWithinLimits(CatchMeasure measure)
            => measure.HeightM >= 0 && measure.HeightM <= TowerLimits.HeightM && measure.OffsetM <= TowerLimits.OffsetM
                && measure.SurfaceMps <= TowerLimits.SurfaceMps && measure.TiltDeg <= TowerLimits.TiltDeg;

        /// <summary>The names of the values other than the height that are over their limits.</summary>
        public static IReadOnlyList<string> Exceeded(CatchMeasure measure)
        {
            List<string> exceeded = new List<string>();
            if (measure.OffsetM > TowerLimits.OffsetM)
                exceeded.Add("offset_m");
            if (measure.SurfaceMps > TowerLimits.SurfaceMps)
                exceeded.Add("surface_mps");
            if (measure.TiltDeg > TowerLimits.TiltDeg)
                exceeded.Add("tilt_deg");
            return exceeded;
        }

        /// <summary>
        /// The part went below the height range from above since the frame before; false when there is no frame before.
        /// </summary>
        public static bool HasPassedDown(double? previousHeightM, double heightM) => previousHeightM >= 0 && heightM < 0;
    }
}
