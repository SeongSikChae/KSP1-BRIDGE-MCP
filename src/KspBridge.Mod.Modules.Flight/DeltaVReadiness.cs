namespace KspBridge.Mod.Modules.Flight
{
    /// <summary>Whether a vessel's delta-v values can be given (pure).</summary>
    internal static class DeltaVReadiness
    {
        /// <summary>
        /// Why no delta-v values can be given; null when they can. The game computes delta-v only for the active vessel, so
        /// values a vessel holds from when it was active are not current.
        /// </summary>
        public static string Why(bool isActiveVessel, bool hasCalculator, bool isReady)
        {
            if (!isActiveVessel)
                return "the game computes delta-v only for the active vessel, and this vessel is not the active one";
            if (!hasCalculator)
                return "the game's delta-v calculator is not attached to the vessel yet";
            return isReady ? null : "the game's delta-v calculator has not finished its first calculation yet";
        }
    }
}
