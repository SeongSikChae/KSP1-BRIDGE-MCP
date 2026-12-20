using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Parts
{
    /// <summary>Turns part facts into the answer shape of get_parts (C01-E1): dictionaries and lists the core's JSON writer takes.</summary>
    public static class PartReport
    {
        private static readonly HashSet<string> StatesWithPartner = new HashSet<string>
        {
            "Docked (dockee)", "Docked (docker)", "Docked (same vessel)", "PreAttached",
        };

        /// <summary>The get_parts answer: every part in the order given.</summary>
        public static Dictionary<string, object> Build(IReadOnlyList<PartFacts> parts)
        {
            List<object> lines = new List<object>(parts.Count);
            foreach (PartFacts part in parts)
                lines.Add(Describe(part));
            return new Dictionary<string, object> { ["parts"] = lines };
        }

        public static Dictionary<string, object> Describe(PartFacts part)
        {
            return new Dictionary<string, object>
            {
                ["id"] = part.Id,
                ["name"] = part.Name,
                ["title"] = part.Title,
                ["events"] = Events(part.Events),
                ["resources"] = Resources(part.Resources),
                ["deployables"] = Deployables(part.Deployables),
                ["docking_ports"] = DockingPorts(part.DockingPorts),
                ["parachutes"] = Parachutes(part.Parachutes),
            };
        }

        private static List<object> Parachutes(IReadOnlyList<ParachuteFact> facts)
        {
            List<object> lines = new List<object>(facts.Count);
            foreach (ParachuteFact fact in facts)
                lines.Add(new Dictionary<string, object>
                {
                    ["module_index"] = fact.ModuleIndex,
                    ["state"] = fact.State,
                    ["safety"] = fact.Safety,
                });
            return lines;
        }

        private static List<object> Events(IReadOnlyList<EventFact> facts)
        {
            List<object> lines = new List<object>(facts.Count);
            foreach (EventFact fact in facts)
                lines.Add(new Dictionary<string, object>
                {
                    ["module_index"] = fact.ModuleIndex,
                    ["module"] = fact.Module,
                    ["event"] = fact.EventName,
                    ["title"] = fact.Title,
                });
            return lines;
        }

        private static List<object> Resources(IReadOnlyList<ResourceFact> facts)
        {
            List<object> lines = new List<object>(facts.Count);
            foreach (ResourceFact fact in facts)
                lines.Add(new Dictionary<string, object>
                {
                    ["name"] = fact.Name,
                    ["amount"] = fact.Amount,
                    ["max"] = fact.Max,
                    ["locked"] = !fact.FlowState,
                });
            return lines;
        }

        private static List<object> Deployables(IReadOnlyList<DeployableFact> facts)
        {
            List<object> lines = new List<object>(facts.Count);
            foreach (DeployableFact fact in facts)
                lines.Add(new Dictionary<string, object>
                {
                    ["module_index"] = fact.ModuleIndex,
                    ["module"] = fact.Module,
                    ["state"] = fact.State,
                });
            return lines;
        }

        private static List<object> DockingPorts(IReadOnlyList<DockingPortFact> facts)
        {
            List<object> lines = new List<object>(facts.Count);
            foreach (DockingPortFact fact in facts)
                lines.Add(new Dictionary<string, object>
                {
                    ["module_index"] = fact.ModuleIndex,
                    ["state"] = fact.State,
                    ["docked_part_id"] = StatesWithPartner.Contains(fact.State) ? fact.PartnerPartId : null,
                });
            return lines;
        }
    }
}
