namespace KspBridge.Mod.Modules.Control
{
    /// <summary>The SAS of one vessel through the game: its SAS action group and its autopilot.</summary>
    internal sealed class GameSasVessel : ISasVessel
    {
        private readonly Vessel vessel;

        public GameSasVessel(Vessel vessel) => this.vessel = vessel;

        public bool SasEnabled => vessel.ActionGroups[KSPActionGroup.SAS];

        public bool AutopilotEnabled => vessel.Autopilot.Enabled;

        public VesselAutopilot.AutopilotMode Mode => vessel.Autopilot.Mode;

        public FlightGlobals.SpeedDisplayModes Reference => FlightGlobals.speedDisplayMode;

        public bool CanEngageSas() => vessel.Autopilot.SAS.CanEngageSAS();

        public bool CanSetMode(VesselAutopilot.AutopilotMode mode) => vessel.Autopilot.CanSetMode(mode);

        public void SetSasEnabled(bool enabled) => vessel.ActionGroups.SetGroup(KSPActionGroup.SAS, enabled);

        public void EnableAutopilot() => vessel.Autopilot.Enable();

        public bool SetMode(VesselAutopilot.AutopilotMode mode) => vessel.Autopilot.SetMode(mode);
    }
}
