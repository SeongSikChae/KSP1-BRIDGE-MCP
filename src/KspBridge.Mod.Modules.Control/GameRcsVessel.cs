namespace KspBridge.Mod.Modules.Control
{
    /// <summary>The RCS of one vessel through the game: its RCS action group, rails state and controllability.</summary>
    internal sealed class GameRcsVessel : IRcsVessel
    {
        private readonly Vessel vessel;

        public GameRcsVessel(Vessel vessel) => this.vessel = vessel;

        public bool RcsEnabled => vessel.ActionGroups[KSPActionGroup.RCS];

        public bool OnRails => vessel.packed;

        public bool Controllable => vessel.IsControllable;

        public void SetRcsEnabled(bool enabled) => vessel.ActionGroups.SetGroup(KSPActionGroup.RCS, enabled);
    }
}
