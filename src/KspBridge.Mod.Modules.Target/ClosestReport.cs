using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Target
{
    /// <summary>closest and closest_unavailable of an answer that has a target (C01-E2): exactly one of the two is null.</summary>
    internal sealed class ClosestReport
    {
        private ClosestReport(Dictionary<string, object> closest, string unavailable)
        {
            Closest = closest;
            Unavailable = unavailable;
        }

        /// <summary>The closest object of an answer; null when there is none to give.</summary>
        public Dictionary<string, object> Closest { get; }

        /// <summary>The reason code; null when <see cref="Closest"/> is given.</summary>
        public string Unavailable { get; }

        public static ClosestReport ForBodyTarget() => Without("body_target");

        /// <summary>
        /// The next closest approach within one period of the reference orbit: the orbit after the last node, or the active
        /// vessel's orbit without nodes. When several reasons hold, the one listed first in C01-E2 is given.
        /// </summary>
        /// <param name="now">The universal time of the call.</param>
        /// <param name="nodes">The active vessel's maneuver nodes in UT order.</param>
        /// <param name="target">The target vessel, or the vessel of the target docking port.</param>
        public static ClosestReport ForCraftTarget(double now, IReadOnlyList<NodeFacts> nodes, CraftFacts active,
            CraftFacts target)
        {
            OrbitFacts reference = active.Orbit;
            double fromUt = now;
            if (nodes.Count > 0)
            {
                NodeFacts last = nodes[nodes.Count - 1];
                reference = last.After;
                fromUt = Math.Max(now, last.Ut);
            }

            if (reference == null)
                return Without("no_orbit");
            if (target.Orbit.Body != reference.Body)
                return Without("other_body");
            if (!(reference.Track.PeriodS is double period))
                return Without("open_orbit");
            if (active.IsOnSurface || target.IsOnSurface)
                return Without("surface");

            Approach approach = ClosestApproach.Find(reference.Track, target.Orbit.Track, fromUt, fromUt + period);
            return new ClosestReport(new Dictionary<string, object>
            {
                ["ut"] = approach.Ut,
                ["in_s"] = approach.Ut - now,
                ["distance_m"] = approach.DistanceM,
                ["relative_speed_mps"] = approach.RelativeSpeedMps,
            }, null);
        }

        private static ClosestReport Without(string reason) => new ClosestReport(null, reason);
    }
}
