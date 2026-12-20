using KspBridge.Mod.Core;
using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Control
{
    /// <summary>set_sas: turns the SAS of the active vessel on or off and sets its mode, after the entry check and before any change is made.</summary>
    internal sealed class SasService
    {
        private readonly FreeControlEntry entry;
        private readonly Func<Vessel, ISasVessel> openSas;

        public SasService(FreeControlEntry entry, Func<Vessel, ISasVessel> openSas)
        {
            this.entry = entry;
            this.openSas = openSas;
        }

        public Dictionary<string, object> Set(Dictionary<string, object> args)
        {
            Vessel vessel = entry.Enter();
            SasRequest request = SasRequest.Read(args);
            ISasVessel sas = openSas(vessel);

            if (request.TurnsOn)
            {
                if (!sas.CanEngageSas())
                    throw BridgeException.BadRequest("the vessel cannot engage SAS (no usable SAS)");
                if (request.Mode is VesselAutopilot.AutopilotMode wanted && !sas.CanSetMode(wanted))
                    throw BridgeException.BadRequest("the SAS mode '" + SasModeNames.NameOf(wanted) + "' cannot be set now");
                TurnOn(sas, request.Mode);
            }
            else
            {
                sas.SetSasEnabled(false);
            }

            return Describe(sas);
        }

        private static void TurnOn(ISasVessel sas, VesselAutopilot.AutopilotMode? mode)
        {
            if (!sas.SasEnabled)
            {
                sas.SetSasEnabled(true);
                sas.EnableAutopilot();
            }

            if (mode is VesselAutopilot.AutopilotMode wanted)
            {
                if (!sas.AutopilotEnabled)
                    sas.EnableAutopilot();
                if (!sas.SetMode(wanted))
                    throw new InvalidOperationException("the game did not set the SAS mode '" + SasModeNames.NameOf(wanted) + "'");
            }
        }

        private static Dictionary<string, object> Describe(ISasVessel sas)
        {
            bool enabled = sas.SasEnabled;
            return new Dictionary<string, object>
            {
                ["sas"] = enabled,
                ["mode"] = enabled ? SasModeNames.NameOf(sas.Mode) : null,
                ["reference"] = SasReferenceNames.NameOf(sas.Reference),
            };
        }
    }
}
