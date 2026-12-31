using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Modules.Tower
{
    /// <summary>The answer of the tower tools (C01-E2): the towers that stand, in number order, and the catch limits.</summary>
    internal static class TowerReport
    {
        public static Dictionary<string, object> Build(IReadOnlyList<CatchTower> towers)
            => new Dictionary<string, object>
            {
                ["towers"] = towers.Select(Item).ToList(),
                ["limits"] = new Dictionary<string, object>
                {
                    ["height_m"] = TowerLimits.HeightM,
                    ["offset_m"] = TowerLimits.OffsetM,
                    ["surface_mps"] = TowerLimits.SurfaceMps,
                    ["tilt_deg"] = TowerLimits.TiltDeg,
                },
            };

        public static string StateName(TowerState state) => state.ToString().ToLowerInvariant();

        private static Dictionary<string, object> Item(CatchTower tower)
            => new Dictionary<string, object>
            {
                ["tower"] = tower.Site.Number,
                ["latitude_deg"] = tower.Site.LatitudeDeg,
                ["longitude_deg"] = tower.Site.LongitudeDeg,
                ["heading_deg"] = tower.Site.HeadingDeg,
                ["ground_altitude_m"] = tower.GroundAltitudeM,
                ["catch_altitude_m"] = tower.CatchAltitudeM,
                ["state"] = StateName(tower.State),
                ["caught"] = tower.Caught(),
            };
    }
}
