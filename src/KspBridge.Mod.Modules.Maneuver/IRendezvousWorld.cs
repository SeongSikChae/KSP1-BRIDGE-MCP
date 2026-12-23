using KspBridge.Mod.Modules.Target;

namespace KspBridge.Mod.Modules.Maneuver
{
    /// <summary>The active vessel and the target at one time, with what of their body the planning reads.</summary>
    internal sealed class RendezvousStates
    {
        public RendezvousStates(OrbitState active, OrbitState target, double gravParameter, double bodyRadiusM, double pathFloorM)
        {
            Active = active;
            Target = target;
            GravParameter = gravParameter;
            BodyRadiusM = bodyRadiusM;
            PathFloorM = pathFloorM;
        }

        /// <summary>On the reference orbit, relative to its body, in the coordinates of the node frame.</summary>
        public OrbitState Active { get; }

        /// <summary>On the target vessel's orbit, in the same coordinates.</summary>
        public OrbitState Target { get; }

        public double GravParameter { get; }
        public double BodyRadiusM { get; }

        /// <summary>The altitude a path must not go below: the atmosphere top, or the highest terrain without an atmosphere.</summary>
        public double PathFloorM { get; }
    }

    /// <summary>The game's orbit after a new node, with the target's orbit read the same way.</summary>
    internal sealed class NodeAfter
    {
        public NodeAfter(OrbitTrack orbit, OrbitTrack target, bool isAroundTargetBody)
        {
            Orbit = orbit;
            Target = target;
            IsAroundTargetBody = isAroundTargetBody;
        }

        public OrbitTrack Orbit { get; }
        public OrbitTrack Target { get; }

        /// <summary>The orbit after the node goes around the body the target's orbit goes around.</summary>
        public bool IsAroundTargetBody { get; }
    }

    /// <summary>A node just added to the flight plan.</summary>
    internal interface IRendezvousNode
    {
        /// <summary>The game's node; what create_node answers with.</summary>
        ManeuverNode Node { get; }

        void SetDeltaV(double radialMps, double normalMps, double progradeMps);

        /// <summary>Null when the game has no orbit after the node.</summary>
        NodeAfter ReadAfter();

        void Remove();
    }

    /// <summary>The game as planning a node towards the target sees it.</summary>
    internal interface IRendezvousWorld
    {
        double ReadUniversalTime();

        /// <summary>
        /// Makes the game recompute the active vessel's flight plan from its orbit now. The game may remove a node whose time
        /// has passed, so nodes are read after it.
        /// </summary>
        void UpdateFlightPlan();

        /// <summary>The UT of the last node; null without nodes.</summary>
        double? ReadLastNodeUt();

        /// <summary>The active vessel is landed, splashed or on the launch pad.</summary>
        bool ReadActiveOnSurface();

        /// <summary>
        /// The orbit after the last node, or the active vessel's orbit without nodes; null when the last node has no orbit
        /// after it.
        /// </summary>
        ReferenceOrbit ReadReferenceOrbit();

        /// <summary>Null without a target.</summary>
        RendezvousTarget ReadTarget();

        /// <summary>Only for a target that is a vessel around the body of the reference orbit.</summary>
        RendezvousStates ReadStates(double ut);

        IRendezvousNode AddNode(double ut);
    }
}
