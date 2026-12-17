namespace KspBridge.Mod.Modules.Parts
{
    /// <summary>What one module event says about itself (the game's BaseEvent fields).</summary>
    public readonly struct PartEventState
    {
        public PartEventState(bool active, bool guiActive, bool disabledByVariant, bool advancedTweakable)
        {
            Active = active;
            GuiActive = guiActive;
            DisabledByVariant = disabledByVariant;
            AdvancedTweakable = advancedTweakable;
        }

        public bool Active { get; }
        public bool GuiActive { get; }
        public bool DisabledByVariant { get; }
        public bool AdvancedTweakable { get; }
    }

    /// <summary>The game setting that decides which events are offered.</summary>
    public readonly struct PartGameState
    {
        public PartGameState(bool advancedTweakablesOn)
        {
            AdvancedTweakablesOn = advancedTweakablesOn;
        }

        /// <summary>The game setting ADVANCED_TWEAKABLES.</summary>
        public bool AdvancedTweakablesOn { get; }
    }

    /// <summary>
    /// Whether a module event of an active-vessel part is an action that can be run. The game's input locks and the vessel's
    /// control state play no part: an event that is shown to the player and not switched off by the part variant can be run,
    /// and one that needs the advanced tweakables setting can be run only when that setting is on.
    /// </summary>
    public static class PartEventRule
    {
        public static bool CanRun(PartEventState evt, PartGameState game)
        {
            if (!game.AdvancedTweakablesOn && evt.AdvancedTweakable)
                return false;
            return evt.GuiActive && evt.Active && !evt.DisabledByVariant;
        }
    }
}
