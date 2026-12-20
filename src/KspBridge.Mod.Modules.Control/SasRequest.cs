using KspBridge.Mod.Core;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Control
{
    /// <summary>The input of set_sas: turn SAS on or off, and for on the mode to set. A JSON null counts as an input not given.</summary>
    internal sealed class SasRequest
    {
        private SasRequest(bool turnsOn, VesselAutopilot.AutopilotMode? mode)
        {
            TurnsOn = turnsOn;
            Mode = mode;
        }

        public bool TurnsOn { get; }

        /// <summary>The mode to set; null when none was given. Never set when <see cref="TurnsOn"/> is false.</summary>
        public VesselAutopilot.AutopilotMode? Mode { get; }

        public static SasRequest Read(Dictionary<string, object> args)
        {
            string state = args.Str("state", required: true);
            bool turnsOn;
            switch (state)
            {
                case "on":
                    turnsOn = true;
                    break;
                case "off":
                    turnsOn = false;
                    break;
                default:
                    throw BridgeException.BadRequest("'state' must be \"on\" or \"off\"");
            }

            string modeName = args.Str("mode");
            if (modeName == null)
                return new SasRequest(turnsOn, null);

            if (!SasModeNames.TryGetMode(modeName, out VesselAutopilot.AutopilotMode mode))
                throw BridgeException.BadRequest("'mode' must be one of: " + string.Join(", ", SasModeNames.Names));
            if (!turnsOn)
                throw BridgeException.BadRequest("'mode' is only taken with state \"on\"");
            return new SasRequest(true, mode);
        }
    }
}
