using System;

namespace KspBridge.Mod.Modules.Maneuver
{
    /// <summary>The Stumpff functions of the universal variable form of the two-body problem.</summary>
    internal static class Stumpff
    {
        /// <summary>Below this size the series is used; the closed forms lose precision near 0.</summary>
        private const double SeriesBelow = 0.01;

        /// <summary>C(z) = (1 − cos √z) / z, continued to z ≤ 0.</summary>
        public static double C(double z)
        {
            if (Math.Abs(z) < SeriesBelow)
                return 1.0 / 2 - z * (1.0 / 24 - z * (1.0 / 720 - z * (1.0 / 40320 - z / 3628800)));
            if (z > 0)
            {
                double half = Math.Sin(Math.Sqrt(z) / 2);
                return 2 * half * half / z;
            }
            return (Math.Cosh(Math.Sqrt(-z)) - 1) / -z;
        }

        /// <summary>S(z) = (√z − sin √z) / √z³, continued to z ≤ 0.</summary>
        public static double S(double z)
        {
            if (Math.Abs(z) < SeriesBelow)
                return 1.0 / 6 - z * (1.0 / 120 - z * (1.0 / 5040 - z * (1.0 / 362880 - z / 39916800)));
            double root = Math.Sqrt(Math.Abs(z));
            return z > 0
                ? (root - Math.Sin(root)) / (root * root * root)
                : (Math.Sinh(root) - root) / (root * root * root);
        }
    }
}
