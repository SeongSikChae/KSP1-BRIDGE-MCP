using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Control
{
    /// <summary>The ten SAS mode names of set_sas and the game autopilot mode each one stands for.</summary>
    internal static class SasModeNames
    {
        private static readonly Dictionary<string, VesselAutopilot.AutopilotMode> ModeByName = new Dictionary<string, VesselAutopilot.AutopilotMode>
        {
            ["stability"] = VesselAutopilot.AutopilotMode.StabilityAssist,
            ["prograde"] = VesselAutopilot.AutopilotMode.Prograde,
            ["retrograde"] = VesselAutopilot.AutopilotMode.Retrograde,
            ["normal"] = VesselAutopilot.AutopilotMode.Normal,
            ["antinormal"] = VesselAutopilot.AutopilotMode.Antinormal,
            // The game's RadialIn turns the nose away from the body's centre, and RadialOut turns it toward the centre.
            ["radial_in"] = VesselAutopilot.AutopilotMode.RadialOut,
            ["radial_out"] = VesselAutopilot.AutopilotMode.RadialIn,
            ["target"] = VesselAutopilot.AutopilotMode.Target,
            ["anti_target"] = VesselAutopilot.AutopilotMode.AntiTarget,
            ["maneuver"] = VesselAutopilot.AutopilotMode.Maneuver,
        };

        private static readonly Dictionary<VesselAutopilot.AutopilotMode, string> NameByMode = BuildNameByMode();

        public static IReadOnlyCollection<string> Names => ModeByName.Keys;

        /// <summary>True and the mode when <paramref name="name"/> is one of the ten names (compared exactly).</summary>
        public static bool TryGetMode(string name, out VesselAutopilot.AutopilotMode mode) => ModeByName.TryGetValue(name, out mode);

        public static string NameOf(VesselAutopilot.AutopilotMode mode) => NameByMode[mode];

        private static Dictionary<VesselAutopilot.AutopilotMode, string> BuildNameByMode()
        {
            Dictionary<VesselAutopilot.AutopilotMode, string> names = new Dictionary<VesselAutopilot.AutopilotMode, string>();
            foreach (KeyValuePair<string, VesselAutopilot.AutopilotMode> pair in ModeByName)
                names[pair.Value] = pair.Key;
            return names;
        }
    }
}
