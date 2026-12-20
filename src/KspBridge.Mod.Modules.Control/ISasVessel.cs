namespace KspBridge.Mod.Modules.Control
{
    /// <summary>The SAS of the active vessel as set_sas reads and changes it.</summary>
    internal interface ISasVessel
    {
        /// <summary>The vessel's SAS action group (what get_flight shows as sas).</summary>
        bool SasEnabled { get; }

        /// <summary>The game autopilot's Enabled.</summary>
        bool AutopilotEnabled { get; }

        /// <summary>The game autopilot's current mode; only meaningful as the SAS mode while SAS is on.</summary>
        VesselAutopilot.AutopilotMode Mode { get; }

        /// <summary>The speed display mode the SAS directions follow.</summary>
        FlightGlobals.SpeedDisplayModes Reference { get; }

        bool CanEngageSas();

        bool CanSetMode(VesselAutopilot.AutopilotMode mode);

        void SetSasEnabled(bool enabled);

        /// <summary>Switches the autopilot on in stability assist mode (the game's Enable).</summary>
        void EnableAutopilot();

        /// <summary>The game's SetMode: false, with nothing changed, when the mode cannot be set.</summary>
        bool SetMode(VesselAutopilot.AutopilotMode mode);
    }
}
