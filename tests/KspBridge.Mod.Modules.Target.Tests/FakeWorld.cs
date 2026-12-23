using KspBridge.Mod.Modules.Flight;
using System;
using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Modules.Target.Tests
{
    /// <summary>A game made of the facts a test gives it; it records the calls that change something.</summary>
    internal sealed class FakeWorld : ITargetWorld
    {
        public OwnControlFacts Control { get; set; } =
            new OwnControlFacts(new PortPose[0], new Pose(Vec.Zero, new Vec(0, 1, 0)));

        public List<VesselFacts> OtherVessels { get; } = new List<VesselFacts>();

        public Vec ActivePosition { get; set; } = Vec.Zero;

        /// <summary>Vessel id to whether it is the active one.</summary>
        public Dictionary<uint, bool> Vessels { get; } = new Dictionary<uint, bool>();

        public Dictionary<uint, PartFacts> Parts { get; } = new Dictionary<uint, PartFacts>();

        public Dictionary<string, BodyFacts> Bodies { get; } = new Dictionary<string, BodyFacts>();

        public CurrentTargetFacts Current { get; set; }

        public TargetStateFacts TargetState { get; set; } = TargetStateFacts.VesselOrBody(Vec.Zero, new Vec[0]);

        public IReadOnlyList<Vec> ActiveOrbitVelocities { get; set; } = new Vec[0];

        /// <summary>The requests SetTarget got, and null for every ClearTarget, in the order of the calls.</summary>
        public List<TargetRequest> TargetChanges { get; } = new List<TargetRequest>();

        public double Now { get; set; }

        public List<NodeFacts> Nodes { get; } = new List<NodeFacts>();

        public CraftFacts ActiveCraft { get; set; } = Orbiting("Mun", new TestOrbit(250000, 0));

        public CraftFacts TargetCraft { get; set; } = Orbiting("Mun", new TestOrbit(260000, 0, argumentDeg: 30));

        /// <summary>What a recompute of the flight plan does to the nodes.</summary>
        public Action<List<NodeFacts>> Recompute { get; set; } = nodes => { };

        /// <summary>The target changes and flight plan recomputes, in the order of the calls.</summary>
        public List<string> Calls { get; } = new List<string>();

        public int Recomputes => Calls.Count(call => call == "recompute");

        public static CraftFacts Orbiting(string body, TestOrbit orbit, string situation = "ORBITING")
            => new CraftFacts(situation, orbit.Around(body));

        public OwnControlFacts ReadOwnControl() => Control;

        public IReadOnlyList<VesselFacts> ReadOtherVessels() => OtherVessels;

        public Vec ReadActiveVesselPosition() => ActivePosition;

        public bool? IsActiveVessel(uint vesselId)
            => Vessels.TryGetValue(vesselId, out bool isActive) ? isActive : (bool?)null;

        public PartFacts FindPart(uint partId) => Parts.TryGetValue(partId, out PartFacts part) ? part : null;

        public BodyFacts FindBody(string name) => Bodies.TryGetValue(name, out BodyFacts body) ? body : null;

        public CurrentTargetFacts ReadCurrentTarget() => Current;

        public TargetStateFacts ReadTargetState() => TargetState;

        public IReadOnlyList<Vec> ReadActiveOrbitVelocities() => ActiveOrbitVelocities;

        public double ReadUniversalTime() => Now;

        public IReadOnlyList<NodeFacts> ReadNodes() => Nodes.ToArray();

        public CraftFacts ReadActiveCraft() => ActiveCraft;

        public CraftFacts ReadTargetCraft() => TargetCraft;

        public void UpdateFlightPlan()
        {
            Calls.Add("recompute");
            Recompute(Nodes);
        }

        public void SetTarget(TargetRequest request)
        {
            Calls.Add("set");
            TargetChanges.Add(request);
            Current = Targeted(IdentityOf(request));
        }

        public void ClearTarget()
        {
            Calls.Add("clear");
            TargetChanges.Add(null);
            Current = null;
        }

        /// <summary>A target the game keeps.</summary>
        public static CurrentTargetFacts Targeted(TargetIdentity identity)
            => CurrentTargetFacts.Alive(identity, sharesMainBodyOrbitDriver: false, isBodyAboveMainBody: false, hasTransform: true,
                isActiveTargetable: false, isOfActiveVessel: false);

        /// <summary>The fake names a vessel "Craft" with its id; a port is on vessel 100.</summary>
        private static TargetIdentity IdentityOf(TargetRequest request)
        {
            switch (request)
            {
                case TargetRequest.ForVessel vessel:
                    return TargetIdentity.Vessel(vessel.VesselId, "Craft " + vessel.VesselId);
                case TargetRequest.ForPort port:
                    return TargetIdentity.Port(100, port.PartId, (int)port.ModuleIndex, "Craft 100");
                default:
                    return TargetIdentity.Body(((TargetRequest.ForBody)request).Name);
            }
        }
    }
}
