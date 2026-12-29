namespace KspBridge.Mod.Core
{
    /// <summary>Whether the game has stopped flying a vessel that is not active because of how far it is from the active one.</summary>
    internal static class PhysicsRange
    {
        /// <summary>
        /// True when the vessel is unloaded, or is left on rails at or beyond <paramref name="unpackDistanceM"/> although neither
        /// a rails warp nor the active vessel being on rails put it there.
        /// </summary>
        public static bool IsOutOfRange(bool loaded, bool packed, bool railsMode, double warpRate, double maxPhysicsRate,
            bool activePacked, double distanceM, double unpackDistanceM)
        {
            bool railsWarping = railsMode && warpRate > maxPhysicsRate;
            return !loaded || (packed && !railsWarping && !activePacked && distanceM >= unpackDistanceM);
        }
    }
}
