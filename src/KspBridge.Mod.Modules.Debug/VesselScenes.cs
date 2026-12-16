namespace KspBridge.Mod.Modules.Debug
{
    /// <summary>Which scenes the vessel tools accept (pure; scene names are the get_status scene values).</summary>
    public static class VesselScenes
    {
        public const string SpaceCenter = "SPACECENTER";
        public const string Flight = "FLIGHT";

        public static bool Accepts(string scene) => scene == SpaceCenter || scene == Flight;

        /// <summary>The not_ready message of a tool called in a scene it does not accept.</summary>
        public static string RefusalMessage(string tool, string scene)
            => tool + " needs the space center (" + SpaceCenter + ") or the flight scene (" + Flight + ") (now " +
               (string.IsNullOrEmpty(scene) ? "no scene" : scene) + ")";
    }
}
