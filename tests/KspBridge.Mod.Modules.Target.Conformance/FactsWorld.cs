using KspBridge.Mod.Modules.Flight;
using KspBridge.Mod.Modules.Target.Tests;
using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Target.Conformance
{
    /// <summary>
    /// A game made of the facts of one input line. It notes whether the target was set or cleared and keeps reading as the
    /// target it was made with, so the answer after a change says nothing about what was changed.
    /// </summary>
    internal sealed class FactsWorld : ITargetWorld
    {
        public Func<uint, bool?> VesselIsActive { get; set; } = id => null;

        public Func<uint, PartFacts> Part { get; set; } = id => null;

        public Func<string, BodyFacts> Body { get; set; } = name => null;

        public Vec ActivePosition { get; set; } = Vec.Zero;

        public OwnControlFacts Control { get; set; }

        public CurrentTargetFacts Current { get; set; }

        public TargetStateFacts TargetState { get; set; }

        public IReadOnlyList<Vec> ActiveOrbitVelocities { get; set; }

        public double Now { get; set; }

        public IReadOnlyList<NodeFacts> Nodes { get; set; } = new NodeFacts[0];

        public CraftFacts ActiveCraft { get; set; }

        public CraftFacts TargetCraft { get; set; }

        public bool TargetChanged { get; private set; }

        /// <summary>A target that the game keeps.</summary>
        public static CurrentTargetFacts Targeted(TargetIdentity identity)
            => CurrentTargetFacts.Alive(identity, sharesMainBodyOrbitDriver: false, isBodyAboveMainBody: false, hasTransform: true,
                isActiveTargetable: false, isOfActiveVessel: false);

        /// <summary>
        /// A game with a target to take relative values from. The vessels stand on the ground, so no closest approach is
        /// searched for.
        /// </summary>
        public static FactsWorld Observing(OwnControlFacts control, TargetIdentity target, TargetStateFacts state,
            Vec activeVelocity)
        {
            CraftFacts grounded = new CraftFacts("LANDED", new TestOrbit(250000, 0).Around("Sun"));
            return new FactsWorld
            {
                Control = control,
                Current = Targeted(target),
                TargetState = state,
                ActiveOrbitVelocities = new[] { activeVelocity },
                ActiveCraft = grounded,
                TargetCraft = grounded,
            };
        }

        public OwnControlFacts ReadOwnControl() => Control;

        public IReadOnlyList<VesselFacts> ReadOtherVessels() => new VesselFacts[0];

        public Vec ReadActiveVesselPosition() => ActivePosition;

        public bool? IsActiveVessel(uint vesselId) => VesselIsActive(vesselId);

        public PartFacts FindPart(uint partId) => Part(partId);

        public BodyFacts FindBody(string name) => Body(name);

        public CurrentTargetFacts ReadCurrentTarget() => Current;

        public TargetStateFacts ReadTargetState() => TargetState;

        public IReadOnlyList<Vec> ReadActiveOrbitVelocities() => ActiveOrbitVelocities;

        public double ReadUniversalTime() => Now;

        public IReadOnlyList<NodeFacts> ReadNodes() => Nodes;

        public CraftFacts ReadActiveCraft() => ActiveCraft;

        public CraftFacts ReadTargetCraft() => TargetCraft;

        public void UpdateFlightPlan()
        {
        }

        public void SetTarget(TargetRequest request) => TargetChanged = true;

        public void ClearTarget() => TargetChanged = true;
    }
}
