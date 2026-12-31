using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Tower
{
    /// <summary>
    /// Where a tower stands on the home body: the ground right below its catch point, and the compass direction from its
    /// pillar to that point.
    /// </summary>
    internal sealed class TowerSite
    {
        /// <summary>Height of the catch point, halfway between the two arms, above the ground of the site.</summary>
        public const double CatchHeightM = 30;

        /// <summary>The sites of the two towers, in tower number order.</summary>
        public static IReadOnlyList<TowerSite> All { get; } = Array.AsReadOnly(new[]
        {
            new TowerSite(1, -0.144954, -74.567228, 90),
            new TowerSite(2, -0.159278, -74.605425, 90),
        });

        private TowerSite(int number, double latitudeDeg, double longitudeDeg, double headingDeg)
        {
            Number = number;
            LatitudeDeg = latitudeDeg;
            LongitudeDeg = longitudeDeg;
            HeadingDeg = headingDeg;
        }

        public int Number { get; }
        public double LatitudeDeg { get; }
        public double LongitudeDeg { get; }
        public double HeadingDeg { get; }
    }
}
