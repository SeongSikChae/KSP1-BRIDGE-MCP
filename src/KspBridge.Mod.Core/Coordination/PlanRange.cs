namespace KspBridge.Mod.Core
{
    /// <summary>The physics range of a vessel that has had a plan while it is flying; the ground situations keep the game's.</summary>
    internal static class PlanRange
    {
        /// <summary>The distance from the active vessel up to which the vessel stays in physics.</summary>
        private const float PhysicsDistanceM = 800000f;

        // Beyond the physics distance, and load below unload, as the game's own ranges are ordered.
        private const float LoadDistanceM = 825000f;
        private const float UnloadDistanceM = 850000f;

        /// <summary><paramref name="ranges"/> must be the vessel's own copy, never the game's default object.</summary>
        public static void Extend(VesselRanges ranges)
        {
            Extend(ranges.flying);
            Extend(ranges.subOrbital);
            Extend(ranges.orbit);
            Extend(ranges.escaping);
        }

        private static void Extend(VesselRanges.Situation situation)
        {
            situation.pack = PhysicsDistanceM;
            situation.unpack = PhysicsDistanceM;
            situation.load = LoadDistanceM;
            situation.unload = UnloadDistanceM;
        }
    }
}
