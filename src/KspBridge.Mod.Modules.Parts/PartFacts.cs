using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Parts
{
    /// <summary>An action that can be run: module number, module name, event name and display name.</summary>
    public readonly struct EventFact
    {
        public EventFact(int moduleIndex, string module, string eventName, string title)
        {
            ModuleIndex = moduleIndex;
            Module = module;
            EventName = eventName;
            Title = title;
        }

        public int ModuleIndex { get; }
        public string Module { get; }
        public string EventName { get; }
        public string Title { get; }
    }

    /// <summary>One resource of a part as the game holds it (FlowState true means the resource flows).</summary>
    public readonly struct ResourceFact
    {
        public ResourceFact(string name, double amount, double max, bool flowState)
        {
            Name = name;
            Amount = amount;
            Max = max;
            FlowState = flowState;
        }

        public string Name { get; }
        public double Amount { get; }
        public double Max { get; }
        public bool FlowState { get; }
    }

    /// <summary>The deploy state of a deployable module, as the name of the game's DeployState value.</summary>
    public readonly struct DeployableFact
    {
        public DeployableFact(int moduleIndex, string module, string state)
        {
            ModuleIndex = moduleIndex;
            Module = module;
            State = state;
        }

        public int ModuleIndex { get; }
        public string Module { get; }
        public string State { get; }
    }

    /// <summary>The state of a docking port module and the part of its partner port, when it has one.</summary>
    public readonly struct DockingPortFact
    {
        public DockingPortFact(int moduleIndex, string state, uint? partnerPartId)
        {
            ModuleIndex = moduleIndex;
            State = state;
            PartnerPartId = partnerPartId;
        }

        public int ModuleIndex { get; }
        public string State { get; }
        public uint? PartnerPartId { get; }
    }

    /// <summary>One parachute module: its module number, the name of its deployment state and the name of the game's deploy safety verdict.</summary>
    public readonly struct ParachuteFact
    {
        public ParachuteFact(int moduleIndex, string state, string safety)
        {
            ModuleIndex = moduleIndex;
            State = state;
            Safety = safety;
        }

        public int ModuleIndex { get; }
        public string State { get; }
        public string Safety { get; }
    }

    /// <summary>What was read from one part, as plain values.</summary>
    public sealed class PartFacts
    {
        public PartFacts(uint id, string name, string title, IReadOnlyList<EventFact> events, IReadOnlyList<ResourceFact> resources,
            IReadOnlyList<DeployableFact> deployables, IReadOnlyList<DockingPortFact> dockingPorts, IReadOnlyList<ParachuteFact> parachutes)
        {
            Id = id;
            Name = name;
            Title = title;
            Events = events;
            Resources = resources;
            Deployables = deployables;
            DockingPorts = dockingPorts;
            Parachutes = parachutes;
        }

        public uint Id { get; }
        public string Name { get; }
        public string Title { get; }
        public IReadOnlyList<EventFact> Events { get; }
        public IReadOnlyList<ResourceFact> Resources { get; }
        public IReadOnlyList<DeployableFact> Deployables { get; }
        public IReadOnlyList<DockingPortFact> DockingPorts { get; }
        public IReadOnlyList<ParachuteFact> Parachutes { get; }
    }
}
