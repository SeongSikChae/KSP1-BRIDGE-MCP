using KspBridge.Mod.Modules.Flight;
using KspBridge.Mod.Modules.Maneuver;
using KspBridge.Mod.Modules.Target;
using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Maneuver.Tests
{
    /// <summary>
    /// An active vessel on a circular orbit with a target vessel in flight around the same body, until a test says otherwise.
    /// Its game agrees with the planning about the orbit after a node unless a test gives <see cref="After"/>.
    /// </summary>
    internal sealed class FakeRendezvousWorld : IRendezvousWorld
    {
        public const double Now = 1000;

        private const double Period = 2000;

        public RendezvousTarget Target = RendezvousTarget.Craft(isSameBody: true, isOnSurface: false);

        public ReferenceOrbit Reference = Orbit(eccentricity: 0);

        public double? LastNodeUt;

        public bool ActiveOnSurface;

        public TestConic ActiveOrbit = TestConic.Circle(100000);

        public TestConic TargetOrbit = TestConic.Circle(130000, 0.3, Now);

        /// <summary>The orbit after a new node as the game gives it; called when the command reads it.</summary>
        public Func<FakeNode, NodeAfter> After;

        /// <summary>The nodes in the flight plan.</summary>
        public readonly List<FakeNode> Nodes = new List<FakeNode>();

        public int Added;

        public static ReferenceOrbit Orbit(double eccentricity) => new ReferenceOrbit
        {
            Eccentricity = eccentricity,
            Period = Period,
            ObtAt = ut => ut % Period,
            End = SegmentEnd.Final,
        };

        public static OrbitTrack Track(TestConic conic)
            => new OrbitTrack(conic.StateAt, conic.PeriapsisRadiusM, conic.ApoapsisRadiusM, conic.PeriodS, conic.PeriapsisUt,
                TestConic.Mu);

        public double ReadUniversalTime() => Now;

        public void UpdateFlightPlan()
        {
        }

        public double? ReadLastNodeUt() => LastNodeUt;

        public bool ReadActiveOnSurface() => ActiveOnSurface;

        public ReferenceOrbit ReadReferenceOrbit() => Reference;

        public RendezvousTarget ReadTarget() => Target;

        public RendezvousStates ReadStates(double ut)
            => new RendezvousStates(ActiveOrbit.StateAt(ut), TargetOrbit.StateAt(ut), TestConic.Mu, TestConic.Radius,
                TestConic.AtmosphereM);

        public IRendezvousNode AddNode(double ut)
        {
            Added++;
            FakeNode node = new FakeNode(this, ut);
            Nodes.Add(node);
            return node;
        }

        /// <summary>The orbit the delta-v of the node gives, as the planning itself computes it.</summary>
        public TestConic OrbitAfter(FakeNode node)
        {
            OrbitState state = ActiveOrbit.StateAt(node.Ut);
            Vec deltaV = NodeFrame.At(state.Position, state.Velocity).ToVector(node.ProgradeMps, node.NormalMps, node.RadialMps);
            return TestConic.Through(new OrbitState(state.Position, state.Velocity + deltaV), node.Ut);
        }

        internal sealed class FakeNode : IRendezvousNode
        {
            private readonly FakeRendezvousWorld world;

            public FakeNode(FakeRendezvousWorld world, double ut)
            {
                this.world = world;
                Ut = ut;
            }

            public double Ut { get; }
            public double RadialMps { get; private set; }
            public double NormalMps { get; private set; }
            public double ProgradeMps { get; private set; }

            /// <summary>There is no game node to hand back.</summary>
            public ManeuverNode Node => null;

            public void SetDeltaV(double radialMps, double normalMps, double progradeMps)
            {
                RadialMps = radialMps;
                NormalMps = normalMps;
                ProgradeMps = progradeMps;
            }

            public NodeAfter ReadAfter()
                => world.After != null
                    ? world.After(this)
                    : new NodeAfter(Track(world.OrbitAfter(this)), Track(world.TargetOrbit), isAroundTargetBody: true);

            public void Remove() => world.Nodes.Remove(this);
        }
    }
}
