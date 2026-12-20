namespace KspBridge.Mod.Modules.Control
{
    /// <summary>What set_rcs reads and writes on the active vessel: its RCS action group and the states that refuse a translation.</summary>
    internal interface IRcsVessel
    {
        bool RcsEnabled { get; }

        /// <summary>The vessel is on rails (packed): the game gives it no control input.</summary>
        bool OnRails { get; }

        bool Controllable { get; }

        void SetRcsEnabled(bool enabled);
    }
}
