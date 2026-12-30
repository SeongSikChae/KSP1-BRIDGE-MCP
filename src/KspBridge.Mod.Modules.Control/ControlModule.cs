using KspBridge.Mod.Core;
using KspBridge.Mod.Modules.Flight;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Control
{
    /// <summary>
    /// Basic control: the plan steps throttle, attitude, attitude_off, stage, action_group and switch_vessel, and the requests
    /// control/set_sas and control/set_rcs.
    /// </summary>
    public sealed class ControlModule : IBridgeModule
    {
        private SasService sasService;
        private RcsService rcsService;

        public string Name => "control";

        public void Register(ModuleContext context)
        {
            context.AddStepType(new ThrottleStepType(context.Events));
            context.AddStepType(new AttitudeStepType());
            context.AddStepType(new AttitudeOffStepType());
            context.AddStepType(new StageStepType(context.Events));
            context.AddStepType(new ActionGroupStepType(context.Events));
            context.AddStepType(new SwitchVesselStepType(new GameSwitchVesselWorld()));

            FreeControlEntry setSasEntry = new FreeControlEntry(
                () => ActiveVesselGate.Require(context, "set_sas"),
                () => context.Coordinator.Running);
            sasService = new SasService(setSasEntry, vessel => new GameSasVessel(vessel));
            context.AddHandler("set_sas", SetSas);

            TranslationHolder translations = new TranslationHolder(() => Planetarium.GetUniversalTime());
            context.Translation.Provide(translations.IsActive);
            translations.StopOnGameChanges(context.Subscriptions);

            FreeControlEntry setRcsEntry = new FreeControlEntry(
                () => ActiveVesselGate.Require(context, "set_rcs"),
                () => context.Coordinator.Running);
            rcsService = new RcsService(setRcsEntry, vessel => new GameRcsVessel(vessel), translations, () => Planetarium.GetUniversalTime());
            context.AddHandler("set_rcs", SetRcs);
        }

        private object SetSas(Dictionary<string, object> args) => sasService.Set(args);

        private object SetRcs(Dictionary<string, object> args) => rcsService.Set(args);
    }
}
