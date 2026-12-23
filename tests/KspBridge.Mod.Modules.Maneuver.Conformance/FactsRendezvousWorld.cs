using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Maneuver.Conformance
{
    /// <summary>Thrown when the planning asks for an orbit state, which no line says anything about.</summary>
    internal sealed class OrbitStateReadException : Exception
    {
    }

    /// <summary>
    /// The game of one line: the reference orbit and the target it describes, an active vessel off the surface, no node yet.
    /// </summary>
    internal sealed class FactsRendezvousWorld : IRendezvousWorld
    {
        private const double Now = 1000;

        private readonly ReferenceOrbit reference;
        private readonly RendezvousTarget target;
        private readonly List<FactsNode> nodes = new List<FactsNode>();

        public FactsRendezvousWorld(ReferenceOrbit reference, RendezvousTarget target)
        {
            this.reference = reference;
            this.target = target;
        }

        /// <summary>The nodes differ from the ones at the start.</summary>
        public bool NodesChanged => nodes.Count > 0;

        public double ReadUniversalTime() => Now;

        public void UpdateFlightPlan()
        {
        }

        public double? ReadLastNodeUt() => null;

        public bool ReadActiveOnSurface() => false;

        public ReferenceOrbit ReadReferenceOrbit() => reference;

        public RendezvousTarget ReadTarget() => target;

        public RendezvousStates ReadStates(double ut) => throw new OrbitStateReadException();

        public IRendezvousNode AddNode(double ut)
        {
            FactsNode node = new FactsNode(nodes);
            nodes.Add(node);
            return node;
        }

        private sealed class FactsNode : IRendezvousNode
        {
            private readonly List<FactsNode> nodes;

            public FactsNode(List<FactsNode> nodes) => this.nodes = nodes;

            /// <summary>There is no game node to hand back.</summary>
            public ManeuverNode Node => null;

            public void SetDeltaV(double radialMps, double normalMps, double progradeMps)
            {
            }

            public NodeAfter ReadAfter() => null;

            public void Remove() => nodes.Remove(this);
        }
    }
}
