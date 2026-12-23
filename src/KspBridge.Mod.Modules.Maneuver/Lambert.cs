using KspBridge.Mod.Modules.Flight;
using System;

namespace KspBridge.Mod.Modules.Maneuver
{
    /// <summary>The velocity that takes a two-body orbit from one point to another in a given time, without a full turn.</summary>
    internal static class Lambert
    {
        private const int Halvings = 60;

        /// <summary>
        /// False when there is no such ellipse (the time needs a hyperbola, or the two points are opposite so no orbit plane
        /// is defined).
        /// </summary>
        /// <param name="shortWay">The transfer angle is below 180°.</param>
        /// <param name="departure">The velocity at <paramref name="from"/>.</param>
        public static bool TryDepartureVelocity(Vec from, Vec to, double seconds, double gravParameter, bool shortWay,
            out Vec departure)
        {
            departure = Vec.Zero;
            double r1 = from.Length;
            double r2 = to.Length;
            double cosine = Math.Max(-1, Math.Min(1, Vec.Dot(from, to) / (r1 * r2)));
            double a = (shortWay ? 1 : -1) * Math.Sqrt(r1 * r2 * (1 + cosine));
            if (!(Math.Abs(a) > 1e-6 * Math.Sqrt(r1 * r2)))
                return false;

            double rootMu = Math.Sqrt(gravParameter);
            double Y(double z) => r1 + r2 + a * (z * Stumpff.S(z) - 1) / Math.Sqrt(Stumpff.C(z));
            double Time(double z, double y)
            {
                double x = Math.Sqrt(y / Stumpff.C(z));
                return (x * x * x * Stumpff.S(z) + a * Math.Sqrt(y)) / rootMu;
            }

            // z = 0 is the parabola and 4π² one full turn; the time rises with z between them.
            double low = 0, high = 4 * Math.PI * Math.PI;
            double atLow = Y(low);
            if (atLow >= 0 && Time(low, atLow) > seconds)
                return false;
            for (int i = 0; i < Halvings; i++)
            {
                double z = (low + high) / 2;
                double y = Y(z);
                if (y < 0 || Time(z, y) < seconds)
                    low = z;
                else
                    high = z;
            }

            double found = (low + high) / 2;
            double yFound = Y(found);
            if (!(yFound > 0) || !(Math.Abs(Time(found, yFound) - seconds) <= 1e-6 * seconds))
                return false;
            double f = 1 - yFound / r1;
            double g = a * Math.Sqrt(yFound / gravParameter);
            departure = (to - from * f) * (1 / g);
            return true;
        }
    }
}
