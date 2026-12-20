using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Parts
{
    /// <summary>The part of the parts module that touches the game: reads a part into plain facts.</summary>
    public static class PartSnapshot
    {
        /// <summary>The part of the vessel with this id (the game's persistentId), or null.</summary>
        public static Part FindPart(Vessel vessel, uint id)
        {
            foreach (Part part in vessel.parts)
                if (part.persistentId == id)
                    return part;
            return null;
        }

        public static PartFacts Describe(Part part)
        {
            return new PartFacts(part.persistentId, part.partInfo.name, part.partInfo.title,
                ReadEvents(part), ReadResources(part), ReadDeployables(part), ReadDockingPorts(part), ReadParachutes(part));
        }

        public static PartGameState ReadGameState() => new PartGameState(GameSettings.ADVANCED_TWEAKABLES);

        public static PartEventState ReadEventState(BaseEvent evt)
            => new PartEventState(evt.active, evt.guiActive, evt.EventIsDisabledByVariant, evt.advancedTweakable);

        /// <summary>The module's type for the vessel-split rule; a type that inherits one of the listed ones counts as that one.</summary>
        public static EventModuleKind KindOf(PartModule module)
        {
            if (module is ModuleDecouplerBase)
                return EventModuleKind.DecouplerBase;
            if (module is ModuleDockingNode)
                return EventModuleKind.DockingNode;
            if (module is ModuleGrappleNode)
                return EventModuleKind.GrappleNode;
            if (module is LaunchClamp)
                return EventModuleKind.LaunchClamp;
            if (module is KerbalEVA)
                return EventModuleKind.EvaKerbal;
            if (module is ModuleTestSubject)
                return EventModuleKind.TestSubject;
            return EventModuleKind.Other;
        }

        /// <summary>Whether the part has a module that separates stages (a decoupler, a docking node, a launch clamp or a service module).</summary>
        public static bool HasStageSeparator(Part part)
        {
            foreach (PartModule module in part.Modules)
                if (module is ModuleDecouplerBase || module is ModuleDockingNode || module is LaunchClamp || module is ModuleServiceModule)
                    return true;
            return false;
        }

        /// <summary>Only a part of the active vessel has actions; one of another vessel (e.g. just split off) has none.</summary>
        private static List<EventFact> ReadEvents(Part part)
        {
            List<EventFact> facts = new List<EventFact>();
            if (part.vessel != FlightGlobals.ActiveVessel)
                return facts;

            PartGameState game = ReadGameState();
            for (int moduleIndex = 0; moduleIndex < part.Modules.Count; moduleIndex++)
            {
                PartModule module = part.Modules[moduleIndex];
                if (!module.isEnabled)
                    continue;
                BaseEventList events = module.Events;
                for (int i = 0; i < events.Count; i++)
                {
                    BaseEvent evt = events.GetByIndex(i);
                    if (PartEventRule.CanRun(ReadEventState(evt), game))
                        facts.Add(new EventFact(moduleIndex, module.moduleName, evt.name, evt.guiName));
                }
            }
            return facts;
        }

        /// <summary>Every resource of the part in the game's order, the hidden ones too.</summary>
        private static List<ResourceFact> ReadResources(Part part)
        {
            List<ResourceFact> facts = new List<ResourceFact>();
            foreach (PartResource resource in part.Resources)
                facts.Add(new ResourceFact(resource.resourceName, resource.amount, resource.maxAmount, resource.flowState));
            return facts;
        }

        private static List<DeployableFact> ReadDeployables(Part part)
        {
            List<DeployableFact> facts = new List<DeployableFact>();
            for (int moduleIndex = 0; moduleIndex < part.Modules.Count; moduleIndex++)
                if (part.Modules[moduleIndex] is ModuleDeployablePart deployable)
                    facts.Add(new DeployableFact(moduleIndex, deployable.moduleName, deployable.deployState.ToString()));
            return facts;
        }

        /// <summary>Every module that is or inherits ModuleParachute, under its number in the part's module list.</summary>
        private static List<ParachuteFact> ReadParachutes(Part part)
        {
            return ParachuteScan.Collect(part.Modules.Count, moduleIndex =>
                part.Modules[moduleIndex] is ModuleParachute chute
                    ? new ParachuteFact(moduleIndex, chute.deploymentState.ToString(), chute.deploymentSafeState.ToString())
                    : (ParachuteFact?)null);
        }

        private static List<DockingPortFact> ReadDockingPorts(Part part)
        {
            List<DockingPortFact> facts = new List<DockingPortFact>();
            for (int moduleIndex = 0; moduleIndex < part.Modules.Count; moduleIndex++)
            {
                if (!(part.Modules[moduleIndex] is ModuleDockingNode port))
                    continue;
                ModuleDockingNode partner = port.otherNode;
                uint? partnerPartId = partner != null && partner.part != null ? partner.part.persistentId : (uint?)null;
                facts.Add(new DockingPortFact(moduleIndex, port.fsm.currentStateName, partnerPartId));
            }
            return facts;
        }
    }
}
