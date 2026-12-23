using System;

namespace KspBridge.Mod.Modules.Maneuver
{
    /// <summary>The node times an intercept search may use, both ends included, without the game.</summary>
    internal readonly struct SearchWindow
    {
        /// <summary>A node time has to lie this far (s) past a bound it must be after or before.</summary>
        private const double PastBoundS = 1e-3;

        private const int LongestPeriods = 10;

        public SearchWindow(double fromUt, double toUt)
        {
            FromUt = fromUt;
            ToUt = toUt;
        }

        public double FromUt { get; }
        public double ToUt { get; }

        /// <summary>
        /// From the start as far as the synodic period of the two orbits, ten periods of the reference orbit at most, cut down
        /// to the times a node can have; null when none is left.
        /// </summary>
        /// <param name="startUt">The time the request names; it may lie before now.</param>
        /// <param name="lastNodeUt">The UT of the last node; null without nodes.</param>
        /// <param name="reference">The reference orbit, a closed one.</param>
        /// <param name="targetPeriodS">Null for an open target orbit.</param>
        public static SearchWindow? For(double startUt, double now, double? lastNodeUt, ReferenceOrbit reference,
            double? targetPeriodS)
        {
            double period = reference.Period;
            // Equal periods give an infinite synodic period, so the ten periods bound it.
            double synodic = 1 / Math.Abs(1 / period - (targetPeriodS is double target ? 1 / target : 0));
            double toUt = startUt + Math.Min(synodic, LongestPeriods * period);
            double after = Math.Max(now, lastNodeUt ?? now);
            double fromUt = startUt > after ? startUt : after + PastBoundS;
            if (reference.End == SegmentEnd.Escape || reference.End == SegmentEnd.Encounter)
                toUt = Math.Min(toUt, reference.EndUt - PastBoundS);
            return fromUt <= toUt ? new SearchWindow(fromUt, toUt) : (SearchWindow?)null;
        }
    }
}
