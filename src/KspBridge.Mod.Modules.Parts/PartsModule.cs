using KspBridge.Mod.Core;
using KspBridge.Mod.Modules.Flight;
using System;
using System.Collections.Generic;
using System.Globalization;

namespace KspBridge.Mod.Modules.Parts
{
    /// <summary>
    /// Parts of the active vessel: parts/get answers each part's id, the actions that can be run, resources, deploy state and
    /// docking port state without changing the vessel; parts/invoke runs one such action of one part and answers that part, but
    /// refuses an action that splits the vessel while the active vessel is on rails;
    /// parts/transfer moves a resource from one part to another at once, when the game's transfer rules allow it.
    /// </summary>
    public sealed class PartsModule : IBridgeModule
    {
        private ModuleContext context;

        public string Name => "parts";

        public void Register(ModuleContext moduleContext)
        {
            context = moduleContext;
            context.AddHandler("get", Get);
            context.AddHandler("invoke", Invoke);
            context.AddHandler("transfer", Transfer);
        }

        private object Get(Dictionary<string, object> args)
        {
            Vessel vessel = ActiveVesselGate.Require(context, "get_parts");
            args.TryGetValue("ids", out object rawIds);

            List<uint> vesselPartIds = new List<uint>(vessel.parts.Count);
            Dictionary<uint, Part> partsById = new Dictionary<uint, Part>(vessel.parts.Count);
            foreach (Part part in vessel.parts)
            {
                vesselPartIds.Add(part.persistentId);
                partsById[part.persistentId] = part;
            }

            IReadOnlyList<uint> selected = PartIds.Resolve(rawIds, vesselPartIds);
            List<PartFacts> facts = new List<PartFacts>(selected.Count);
            foreach (uint id in selected)
                facts.Add(PartSnapshot.Describe(partsById[id]));
            return PartReport.Build(facts);
        }

        private object Invoke(Dictionary<string, object> args)
        {
            Vessel vessel = ActiveVesselGate.Require(context, "invoke_part_event");
            PartEventRequest request = PartEventRequest.Read(args);
            Part part = PartSnapshot.FindPart(vessel, request.PartId)
                ?? throw BridgeException.BadRequest("not a part of the active vessel: " + request.PartId.ToString(CultureInfo.InvariantCulture));

            PartEventChoice choice = request.Choose(ReadModuleEvents(part));
            if (choice.Rejection != null)
                throw BridgeException.BadRequest(choice.Reason);

            PartModule chosenModule = part.Modules[request.ModuleIndex];
            bool eventSplitsVessel = VesselSplitRule.Splits(PartSnapshot.KindOf(chosenModule), request.EventName, PartSnapshot.HasStageSeparator(part));
            string railsRejection = VesselSplitRule.RailsRejection(vessel.packed, eventSplitsVessel);
            if (railsRejection != null)
                throw BridgeException.BadRequest(railsRejection);

            chosenModule.Events.GetByIndex(choice.EventPosition).Invoke();
            return new Dictionary<string, object> { ["part"] = PartReport.Describe(PartSnapshot.Describe(part)) };
        }

        private object Transfer(Dictionary<string, object> args)
        {
            Vessel vessel = ActiveVesselGate.Require(context, "transfer_resource");
            TransferRequest request = TransferRequest.Read(args);
            Part from = FindRequestedPart(vessel, request.FromId, "from_id");
            Part to = FindRequestedPart(vessel, request.ToId, "to_id");
            if (from == to)
                throw BridgeException.BadRequest("from_id and to_id are the same part: " + request.FromId.ToString(CultureInfo.InvariantCulture));

            PartResource fromResource = FindResource(from, request.Resource)
                ?? throw BridgeException.BadRequest("part " + request.FromId.ToString(CultureInfo.InvariantCulture) + " has no resource '" + request.Resource + "'");
            PartResource toResource = FindResource(to, request.Resource)
                ?? throw BridgeException.BadRequest("part " + request.ToId.ToString(CultureInfo.InvariantCulture) + " has no resource '" + request.Resource + "'");

            ResourceTransferDecision decision = ResourceTransferRule.Judge(ReadTransferInput(from, to, fromResource, toResource), request.Amount);
            if (decision.Rejection != null)
                throw BridgeException.BadRequest(decision.Rejection);

            if (decision.Moved > 0)
            {
                to.TransferResource(toResource, decision.Moved, from);
                from.TransferResource(fromResource, -decision.Moved, to);
            }
            return new Dictionary<string, object>
            {
                ["moved"] = decision.Moved,
                ["from_amount"] = fromResource.amount,
                ["to_amount"] = toResource.amount,
            };
        }

        private static Part FindRequestedPart(Vessel vessel, uint id, string field)
            => PartSnapshot.FindPart(vessel, id)
                ?? throw BridgeException.BadRequest("'" + field + "' is not a part of the active vessel: " + id.ToString(CultureInfo.InvariantCulture));

        /// <summary>The part's resource of that name (names compared exactly, case included), or null.</summary>
        private static PartResource FindResource(Part part, string name)
        {
            foreach (PartResource resource in part.Resources)
                if (string.Equals(resource.resourceName, name, StringComparison.Ordinal))
                    return resource;
            return null;
        }

        private static ResourceTransferInput ReadTransferInput(Part from, Part to, PartResource fromResource, PartResource toResource)
        {
            bool obeyCrossfeed = HighLogic.CurrentGame.Parameters.CustomParams<GameParameters.AdvancedParams>().ResourceTransferObeyCrossfeed;
            int resourceId = fromResource.info.id;
            return new ResourceTransferInput(
                fromResource.resourceName,
                ReadTransferEnd(from, fromResource),
                ReadTransferEnd(to, toResource),
                fromResource.info.resourceTransferMode == ResourceTransferMode.NONE,
                GameVariables.Instance.UnlockedFuelTransfer(ScenarioUpgradeableFacilities.GetFacilityLevel(SpaceCenterFacility.ResearchAndDevelopment)),
                obeyCrossfeed,
                !obeyCrossfeed || from.CanCrossfeed(to, resourceId),
                !obeyCrossfeed || to.CanCrossfeed(from, resourceId));
        }

        private static TransferEnd ReadTransferEnd(Part part, PartResource resource)
            => new TransferEnd(part.persistentId, resource.amount, resource.maxAmount, resource.isVisible, ToDirection(resource.flowMode));

        private static ResourceFlowDirection ToDirection(PartResource.FlowMode flowMode)
        {
            switch (flowMode)
            {
                case PartResource.FlowMode.Out: return ResourceFlowDirection.Out;
                case PartResource.FlowMode.In: return ResourceFlowDirection.In;
                case PartResource.FlowMode.Both: return ResourceFlowDirection.Both;
                default: return ResourceFlowDirection.None;
            }
        }

        /// <summary>Every module of the part with its events and whether each is an action that can be run, by the same rule get_parts lists them by.</summary>
        private static List<ModuleEventsFact> ReadModuleEvents(Part part)
        {
            PartGameState game = PartSnapshot.ReadGameState();

            List<ModuleEventsFact> modules = new List<ModuleEventsFact>(part.Modules.Count);
            foreach (PartModule module in part.Modules)
            {
                BaseEventList events = module.Events;
                List<ModuleEventFact> eventFacts = new List<ModuleEventFact>(events.Count);
                for (int i = 0; i < events.Count; i++)
                {
                    BaseEvent evt = events.GetByIndex(i);
                    eventFacts.Add(new ModuleEventFact(evt.name, PartEventRule.CanRun(PartSnapshot.ReadEventState(evt), game)));
                }
                modules.Add(new ModuleEventsFact(module.moduleName, module.isEnabled, eventFacts));
            }
            return modules;
        }
    }
}
