using KspBridge.Mod.Modules.Flight;
using KspBridge.Mod.Modules.Target;
using System.Linq;

namespace KspBridge.Mod.Modules.Maneuver
{
    /// <summary>The part of planning a node towards the target that touches the game.</summary>
    internal sealed class GameRendezvousWorld : IRendezvousWorld
    {
        private readonly Vessel active;

        public GameRendezvousWorld(Vessel active) => this.active = active;

        public double ReadUniversalTime() => Planetarium.GetUniversalTime();

        public void UpdateFlightPlan() => active.patchedConicSolver.UpdateFlightPlan();

        public double? ReadLastNodeUt() => LastNode()?.UT;

        public bool ReadActiveOnSurface() => NodeReader.OnSurface(active);

        public ReferenceOrbit ReadReferenceOrbit()
        {
            Orbit reference = Reference();
            return reference == null ? null : NodeEditor.Reference(reference);
        }

        public RendezvousTarget ReadTarget()
        {
            ActiveTarget target = TargetAccess.Read(active);
            if (target == null)
                return null;
            if (target.Kind == ActiveTargetKind.Body)
                return RendezvousTarget.Body();
            Orbit reference = Reference();
            return RendezvousTarget.Craft(
                isSameBody: reference != null && target.Vessel.orbit.referenceBody == reference.referenceBody,
                isOnSurface: IsOnSurface(target.Vessel));
        }

        public RendezvousStates ReadStates(double ut)
        {
            Orbit reference = Reference();
            CelestialBody body = reference.referenceBody;
            return new RendezvousStates(State(reference, ut), State(TargetOrbit(), ut), body.gravParameter, body.Radius,
                PathFloor(body));
        }

        public IRendezvousNode AddNode(double ut) => new GameNode(this, active.patchedConicSolver.AddManeuverNode(ut));

        private ManeuverNode LastNode() => NodeReader.Nodes(active).LastOrDefault();

        private Orbit Reference()
        {
            ManeuverNode last = LastNode();
            return last != null ? last.nextPatch : active.orbit;
        }

        private Orbit TargetOrbit() => TargetAccess.Read(active).Vessel.orbit;

        private static OrbitState State(Orbit orbit, double ut)
        {
            NodeReader.State(orbit, ut, out Vec position, out Vec velocity);
            return new OrbitState(position, velocity);
        }

        private static double PathFloor(CelestialBody body)
        {
            if (body.atmosphere)
                return body.atmosphereDepth;
            double terrain = body.pqsController != null ? body.pqsController.radiusMax - body.pqsController.radius : 0;
            return terrain > 0 ? terrain : 0;
        }

        private static bool IsOnSurface(Vessel vessel)
            => vessel.situation == Vessel.Situations.LANDED || vessel.situation == Vessel.Situations.SPLASHED
                || vessel.situation == Vessel.Situations.PRELAUNCH;

        private sealed class GameNode : IRendezvousNode
        {
            private readonly GameRendezvousWorld world;

            public GameNode(GameRendezvousWorld world, ManeuverNode node)
            {
                this.world = world;
                Node = node;
            }

            public ManeuverNode Node { get; }

            public void SetDeltaV(double radialMps, double normalMps, double progradeMps)
                => Node.OnGizmoUpdated(new Vector3d(radialMps, normalMps, progradeMps), Node.UT);

            public NodeAfter ReadAfter()
            {
                Orbit after = Node.nextPatch;
                if (after == null)
                    return null;
                Orbit target = world.TargetOrbit();
                return new NodeAfter(TargetAccess.Track(after), TargetAccess.Track(target),
                    after.referenceBody == target.referenceBody);
            }

            public void Remove() => NodeEditor.Remove(world.active.patchedConicSolver, Node);
        }
    }
}
