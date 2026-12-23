using KspBridge.Mod.Modules.Flight;
using System;
using System.Collections.Generic;
using System.Linq;
using UnityEngine;

namespace KspBridge.Mod.Modules.Target
{
    /// <summary>The part of the target module that touches the game.</summary>
    internal sealed class GameTargetWorld : ITargetWorld
    {
        private readonly Vessel active;

        public GameTargetWorld(Vessel active) => this.active = active;

        public OwnControlFacts ReadOwnControl()
        {
            Part controlPart = active.GetReferenceTransformPart();
            List<PortPose> ports = controlPart != null ? ReadPortPoses(controlPart) : new List<PortPose>();

            Transform reference = active.ReferenceTransform;
            return new OwnControlFacts(ports, new Pose(ToVec(reference.position), ToVec(reference.up)));
        }

        public IReadOnlyList<VesselFacts> ReadOtherVessels()
        {
            List<VesselFacts> vessels = new List<VesselFacts>();
            foreach (Vessel vessel in FlightGlobals.Vessels)
                if (vessel != null && vessel != active)
                    vessels.Add(Read(vessel));
            return vessels;
        }

        public Vec ReadActiveVesselPosition() => ToVec(active.transform.position);

        public bool? IsActiveVessel(uint vesselId)
        {
            Vessel vessel = FindVessel(vesselId);
            return vessel == null ? (bool?)null : vessel == active;
        }

        public PartFacts FindPart(uint partId)
        {
            Part part = FindLoadedPart(partId);
            if (part != null)
                return PartFacts.Loaded(part.vessel == active, ReadPortPoses(part));
            return IsOnVesselThatIsNotLoaded(partId) ? PartFacts.NotLoaded() : null;
        }

        public BodyFacts FindBody(string name)
        {
            CelestialBody body = FindCelestialBody(name);
            return body == null ? null : new BodyFacts(body == active.mainBody, body.orbitDriver != null, active.mainBody.HasParent(body));
        }

        public CurrentTargetFacts ReadCurrentTarget()
        {
            ITargetable target = FlightGlobals.fetch.VesselTarget;
            if (target == null)
                return null;
            if (target is UnityEngine.Object unityObject && unityObject == null)
                return CurrentTargetFacts.Destroyed();

            OrbitDriver driver = target.GetOrbitDriver();
            CelestialBody drivenBody = driver != null ? driver.celestialBody : null;
            CelestialBody mainBody = active.mainBody;
            return CurrentTargetFacts.Alive(
                Identify(target),
                sharesMainBodyOrbitDriver: driver == mainBody.GetOrbitDriver(),
                isBodyAboveMainBody: drivenBody != null && mainBody.HasParent(drivenBody),
                hasTransform: target.GetTransform() != null,
                isActiveTargetable: target.GetActiveTargetable(),
                isOfActiveVessel: target.GetVessel() == active);
        }

        public TargetStateFacts ReadTargetState()
        {
            ITargetable target = FlightGlobals.fetch.VesselTarget;
            switch (target)
            {
                case Vessel vessel:
                    return TargetStateFacts.VesselOrBody(ToVec(vessel.ReferenceTransform.position), ReadOrbitVelocities(vessel));
                case ModuleDockingNode port:
                    return TargetStateFacts.Port(ReadNode(port), ReadOrbitVelocities(port.vessel));
                case CelestialBody body:
                    return TargetStateFacts.VesselOrBody(ToVec(body.position), ReadOrbitVelocities(body));
                default:
                    throw new InvalidOperationException("The target is not a vessel, a docking port or a celestial body.");
            }
        }

        public IReadOnlyList<Vec> ReadActiveOrbitVelocities() => ReadOrbitVelocities(active);

        public double ReadUniversalTime() => Planetarium.GetUniversalTime();

        public IReadOnlyList<NodeFacts> ReadNodes()
        {
            List<NodeFacts> nodes = new List<NodeFacts>();
            PatchedConicSolver solver = active.patchedConicSolver;
            if (solver == null || solver.maneuverNodes == null)
                return nodes;
            foreach (ManeuverNode node in solver.maneuverNodes.Where(n => n != null).OrderBy(n => n.UT))
                nodes.Add(new NodeFacts(node.UT, node.nextPatch != null ? ReadOrbit(node.nextPatch) : null));
            return nodes;
        }

        public CraftFacts ReadActiveCraft() => ReadCraft(active);

        public CraftFacts ReadTargetCraft()
        {
            ITargetable target = FlightGlobals.fetch.VesselTarget;
            return ReadCraft(target is ModuleDockingNode port ? port.vessel : (Vessel)target);
        }

        public void UpdateFlightPlan() => active.patchedConicSolver.UpdateFlightPlan();

        public void SetTarget(TargetRequest request) => SetGameTarget(Resolve(request));

        public void ClearTarget() => SetGameTarget(null);

        /// <summary>The second argument makes the game change the target while an input lock holds target selection.</summary>
        private static void SetGameTarget(ITargetable target) => FlightGlobals.fetch.SetVesselTarget(target, true);

        private static ITargetable Resolve(TargetRequest request)
        {
            switch (request)
            {
                case TargetRequest.ForVessel vessel:
                    return FindVessel(vessel.VesselId);
                case TargetRequest.ForPort port:
                    return (ModuleDockingNode)FindLoadedPart(port.PartId).Modules[(int)port.ModuleIndex];
                case TargetRequest.ForBody body:
                    return FindCelestialBody(body.Name);
                default:
                    throw new ArgumentOutOfRangeException(nameof(request));
            }
        }

        private static TargetIdentity Identify(ITargetable target)
        {
            switch (target)
            {
                case Vessel vessel:
                    return TargetIdentity.Vessel(vessel.persistentId, vessel.vesselName);
                case ModuleDockingNode port:
                    return TargetIdentity.Port(port.vessel.persistentId, port.part.persistentId, port.part.Modules.IndexOf(port),
                        port.vessel.vesselName);
                case CelestialBody body:
                    return TargetIdentity.Body(body.bodyName);
                default:
                    return null;
            }
        }

        private static Vessel FindVessel(uint vesselId)
        {
            foreach (Vessel vessel in FlightGlobals.Vessels)
                if (vessel != null && vessel.persistentId == vesselId)
                    return vessel;
            return null;
        }

        private static Part FindLoadedPart(uint partId)
        {
            foreach (Vessel vessel in FlightGlobals.Vessels)
            {
                if (vessel == null || !vessel.loaded)
                    continue;
                foreach (Part part in vessel.parts)
                    if (part.persistentId == partId)
                        return part;
            }
            return null;
        }

        private static bool IsOnVesselThatIsNotLoaded(uint partId)
        {
            foreach (Vessel vessel in FlightGlobals.Vessels)
            {
                if (vessel == null || vessel.loaded || vessel.protoVessel == null)
                    continue;
                foreach (ProtoPartSnapshot part in vessel.protoVessel.protoPartSnapshots)
                    if (part.persistentId == partId)
                        return true;
            }
            return false;
        }

        private static CelestialBody FindCelestialBody(string name)
        {
            foreach (CelestialBody body in FlightGlobals.Bodies)
                if (body.bodyName == name)
                    return body;
            return null;
        }

        private static VesselFacts Read(Vessel vessel)
        {
            return new VesselFacts(vessel.persistentId, vessel.vesselName, vessel.vesselType.ToString(), vessel.situation.ToString(),
                vessel.mainBody.bodyName, vessel.loaded, ToVec(vessel.ReferenceTransform.position),
                vessel.loaded ? ReadPorts(vessel) : null);
        }

        private static List<PortFacts> ReadPorts(Vessel vessel)
        {
            List<PortFacts> ports = new List<PortFacts>();
            foreach (Part part in vessel.parts)
                for (int moduleIndex = 0; moduleIndex < part.Modules.Count; moduleIndex++)
                    if (part.Modules[moduleIndex] is ModuleDockingNode port)
                        ports.Add(new PortFacts(part.persistentId, moduleIndex, part.partInfo.name, port.fsm.currentStateName,
                            new List<string>(port.nodeTypes)));
            return ports;
        }

        private static List<PortPose> ReadPortPoses(Part part)
        {
            List<PortPose> ports = new List<PortPose>();
            for (int moduleIndex = 0; moduleIndex < part.Modules.Count; moduleIndex++)
                if (part.Modules[moduleIndex] is ModuleDockingNode port)
                    ports.Add(new PortPose(moduleIndex, ReadNode(port)));
            return ports;
        }

        private static Pose ReadNode(ModuleDockingNode port)
            => new Pose(ToVec(port.nodeTransform.position), ToVec(port.nodeTransform.forward));

        private static List<Vec> ReadOrbitVelocities(Vessel vessel)
        {
            List<Vec> velocities = new List<Vec> { ToVec(vessel.orbit.GetRelativeVel()) };
            velocities.AddRange(ReadOrbitVelocities(vessel.orbit.referenceBody));
            return velocities;
        }

        /// <summary>From the body up to the one that orbits the root; the root body has no orbit driver.</summary>
        private static List<Vec> ReadOrbitVelocities(CelestialBody body)
        {
            List<Vec> velocities = new List<Vec>();
            for (CelestialBody current = body; current.orbitDriver != null; current = current.referenceBody)
                velocities.Add(ToVec(current.orbit.GetRelativeVel()));
            return velocities;
        }

        private static CraftFacts ReadCraft(Vessel vessel)
            => new CraftFacts(vessel.situation.ToString(), ReadOrbit(vessel.orbit));

        private static OrbitFacts ReadOrbit(Orbit orbit)
            => new OrbitFacts(orbit.referenceBody.bodyName, TargetAccess.Track(orbit));

        private static Vec ToVec(Vector3 v) => new Vec(v.x, v.y, v.z);

        private static Vec ToVec(Vector3d v) => new Vec(v.x, v.y, v.z);
    }
}
