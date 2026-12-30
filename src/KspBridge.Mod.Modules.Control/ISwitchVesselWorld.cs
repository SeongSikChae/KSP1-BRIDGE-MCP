namespace KspBridge.Mod.Modules.Control
{
    /// <summary>The vessels as switch_vessel reads and changes them.</summary>
    internal interface ISwitchVesselWorld
    {
        /// <summary>The active vessel.</summary>
        ISwitchVessel Active { get; }

        /// <summary>The loaded vessel that has the part; null when there is none. A part that has died is on no vessel.</summary>
        ISwitchVessel FindByPart(uint partId);
    }

    /// <summary>One vessel as switch_vessel sees it.</summary>
    internal interface ISwitchVessel
    {
        bool IsActive { get; }

        /// <summary>The vessel is the player's.</summary>
        bool Owned { get; }

        bool Landed { get; }

        /// <summary>Puts the vessel on rails; the game also sets its controls, the throttle included, to zero.</summary>
        void GoOnRails();

        /// <summary>
        /// Makes this loaded vessel, which is not the active one, the active vessel on the same frame. The game's save and
        /// ownership checks are skipped.
        /// </summary>
        void MakeActive();
    }
}
