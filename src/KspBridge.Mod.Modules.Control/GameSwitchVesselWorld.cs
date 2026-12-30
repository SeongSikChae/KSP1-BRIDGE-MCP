namespace KspBridge.Mod.Modules.Control
{
    /// <summary>The vessels of the flight scene through the game.</summary>
    internal sealed class GameSwitchVesselWorld : ISwitchVesselWorld
    {
        public ISwitchVessel Active => new GameSwitchVessel(FlightGlobals.ActiveVessel);

        public ISwitchVessel FindByPart(uint partId)
        {
            // A part that has died stays in the game's lookup until its object is destroyed.
            if (!FlightGlobals.FindLoadedPart(partId, out Part part) || part == null || part.State == PartStates.DEAD || part.vessel == null)
                return null;
            return new GameSwitchVessel(part.vessel);
        }

        private sealed class GameSwitchVessel : ISwitchVessel
        {
            private readonly Vessel vessel;

            public GameSwitchVessel(Vessel vessel) => this.vessel = vessel;

            public bool IsActive => vessel == FlightGlobals.ActiveVessel;

            public bool Owned => vessel.DiscoveryInfo != null && vessel.DiscoveryInfo.Level == DiscoveryLevels.Owned;

            // The game can keep a destroyed vessel active.
            public bool Landed => vessel != null && vessel.Landed;

            public void GoOnRails() => vessel.GoOnRails();

            public void MakeActive() => FlightGlobals.ForceSetActiveVessel(vessel);
        }
    }
}
