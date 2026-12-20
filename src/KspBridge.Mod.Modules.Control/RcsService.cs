using KspBridge.Mod.Core;
using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Control
{
    /// <summary>set_rcs: the RCS group of the active vessel and its free translation, in one fixed order that refuses before it changes anything.</summary>
    internal sealed class RcsService
    {
        private readonly FreeControlEntry entry;
        private readonly Func<Vessel, IRcsVessel> openRcs;
        private readonly TranslationHolder holder;
        private readonly Func<double> clock;

        public RcsService(FreeControlEntry entry, Func<Vessel, IRcsVessel> openRcs, TranslationHolder holder, Func<double> clock)
        {
            this.entry = entry;
            this.openRcs = openRcs;
            this.holder = holder;
            this.clock = clock;
        }

        public Dictionary<string, object> Set(Dictionary<string, object> args)
        {
            Vessel vessel = entry.Enter();
            TranslationRequest request = TranslationRequest.Read(args);
            double ut = clock();
            holder.Current(ut);
            IRcsVessel rcs = openRcs(vessel);

            if (request.Translation != null)
                RequireTranslatable(rcs, request.TurnsOn == true);

            if (request.TurnsOn is bool turnsOn)
            {
                rcs.SetRcsEnabled(turnsOn);
                if (!turnsOn)
                    holder.Stop();
            }

            if (request.Stop)
                holder.Stop();

            if (request.Translation != null)
                holder.Start(vessel, request.Translation, ut + request.Translation.DurationS);

            return new Dictionary<string, object>
            {
                ["rcs"] = rcs.RcsEnabled,
                ["translation"] = holder.Current(ut)?.Describe(),
            };
        }

        private static void RequireTranslatable(IRcsVessel rcs, bool turnsOnInSameCall)
        {
            if (rcs.OnRails)
                throw BridgeException.BadRequest("the active vessel is on rails: it takes no control input, so it cannot translate");
            if (!rcs.Controllable)
                throw BridgeException.BadRequest("the active vessel is not controllable: it cannot translate");
            if (!turnsOnInSameCall && !rcs.RcsEnabled)
                throw BridgeException.BadRequest("the RCS group is off: give state \"on\" in the same call, or turn RCS on first");
        }
    }
}
