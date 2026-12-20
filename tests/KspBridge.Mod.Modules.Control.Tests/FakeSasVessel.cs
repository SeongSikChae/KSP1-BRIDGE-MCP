using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Control.Tests
{
    /// <summary>
    /// A vessel's SAS as the game's VesselAutopilot behaves for set_sas: Enable() switches the autopilot on in stability assist
    /// mode (switching it off first when it is on), SetMode() changes nothing and answers false for a mode that cannot be set and
    /// otherwise stores the mode with the autopilot's switch unchanged. Every interface read and write is counted or recorded;
    /// the public fields are the test's own view and are not counted.
    /// </summary>
    internal sealed class FakeSasVessel : ISasVessel
    {
        public bool SasOn;
        public bool AutopilotOn;
        public VesselAutopilot.AutopilotMode StoredMode = VesselAutopilot.AutopilotMode.StabilityAssist;
        public bool CanEngage = true;
        public FlightGlobals.SpeedDisplayModes ReferenceMode = FlightGlobals.SpeedDisplayModes.Orbit;
        public HashSet<VesselAutopilot.AutopilotMode> UsableModes = new HashSet<VesselAutopilot.AutopilotMode>
        {
            VesselAutopilot.AutopilotMode.StabilityAssist,
            VesselAutopilot.AutopilotMode.Prograde,
            VesselAutopilot.AutopilotMode.Retrograde,
            VesselAutopilot.AutopilotMode.Normal,
            VesselAutopilot.AutopilotMode.Antinormal,
            VesselAutopilot.AutopilotMode.RadialIn,
            VesselAutopilot.AutopilotMode.RadialOut,
            VesselAutopilot.AutopilotMode.Target,
            VesselAutopilot.AutopilotMode.AntiTarget,
            VesselAutopilot.AutopilotMode.Maneuver,
        };

        public int Reads { get; private set; }

        public List<string> Writes { get; } = new List<string>();

        public bool SasEnabled
        {
            get
            {
                Reads++;
                return SasOn;
            }
        }

        public bool AutopilotEnabled
        {
            get
            {
                Reads++;
                return AutopilotOn;
            }
        }

        public VesselAutopilot.AutopilotMode Mode
        {
            get
            {
                Reads++;
                return StoredMode;
            }
        }

        public FlightGlobals.SpeedDisplayModes Reference
        {
            get
            {
                Reads++;
                return ReferenceMode;
            }
        }

        public bool CanEngageSas()
        {
            Reads++;
            return CanEngage;
        }

        public bool CanSetMode(VesselAutopilot.AutopilotMode mode)
        {
            Reads++;
            return UsableModes.Contains(mode);
        }

        public void SetSasEnabled(bool enabled)
        {
            Writes.Add("SetSasEnabled(" + enabled + ")");
            SasOn = enabled;
        }

        public void EnableAutopilot()
        {
            Writes.Add("EnableAutopilot");
            AutopilotOn = true;
            StoredMode = VesselAutopilot.AutopilotMode.StabilityAssist;
        }

        public bool SetMode(VesselAutopilot.AutopilotMode mode)
        {
            Writes.Add("SetMode(" + mode + ")");
            if (!UsableModes.Contains(mode))
                return false;
            StoredMode = mode;
            return true;
        }
    }
}
