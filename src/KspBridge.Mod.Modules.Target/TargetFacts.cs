using KspBridge.Mod.Modules.Flight;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Target
{
    /// <summary>A point and a direction in the game's world coordinates.</summary>
    public readonly struct Pose
    {
        public Pose(Vec position, Vec axis)
        {
            Position = position;
            Axis = axis;
        }

        public Vec Position { get; }
        public Vec Axis { get; }
    }

    /// <summary>The node pose (position and forward) of one docking port module, under its number in the part's module list.</summary>
    internal readonly struct PortPose
    {
        public PortPose(int moduleIndex, Pose node)
        {
            ModuleIndex = moduleIndex;
            Node = node;
        }

        public int ModuleIndex { get; }
        public Pose Node { get; }
    }

    /// <summary>The active vessel's control point: its docking ports and the vessel's reference transform.</summary>
    internal sealed class OwnControlFacts
    {
        public OwnControlFacts(IReadOnlyList<PortPose> controlPartPorts, Pose referenceTransform)
        {
            ControlPartPorts = controlPartPorts;
            ReferenceTransform = referenceTransform;
        }

        /// <summary>The docking port modules of the control reference part; empty when it has none or there is no such part.</summary>
        public IReadOnlyList<PortPose> ControlPartPorts { get; }

        /// <summary>Position and up of the vessel's reference transform.</summary>
        public Pose ReferenceTransform { get; }
    }

    internal sealed class VesselFacts
    {
        public VesselFacts(uint id, string name, string type, string situation, string body, bool loaded, Vec position,
            IReadOnlyList<PortFacts> ports)
        {
            Id = id;
            Name = name;
            Type = type;
            Situation = situation;
            Body = body;
            Loaded = loaded;
            Position = position;
            Ports = ports;
        }

        public uint Id { get; }
        public string Name { get; }
        public string Type { get; }
        public string Situation { get; }
        public string Body { get; }
        public bool Loaded { get; }

        /// <summary>Position of the vessel's reference transform.</summary>
        public Vec Position { get; }

        /// <summary>One entry per docking port module of a loaded vessel; null for a vessel that is not loaded.</summary>
        public IReadOnlyList<PortFacts> Ports { get; }
    }

    /// <summary>A part found by its id.</summary>
    internal sealed class PartFacts
    {
        private PartFacts(bool isLoaded, bool isOnActiveVessel, IReadOnlyList<PortPose> ports)
        {
            IsLoaded = isLoaded;
            IsOnActiveVessel = isOnActiveVessel;
            Ports = ports;
        }

        public static PartFacts Loaded(bool isOnActiveVessel, IReadOnlyList<PortPose> ports)
            => new PartFacts(true, isOnActiveVessel, ports);

        /// <summary>A part of a vessel that is not loaded: it has no module objects, and the active vessel is always loaded.</summary>
        public static PartFacts NotLoaded() => new PartFacts(false, false, new PortPose[0]);

        public bool IsLoaded { get; }
        public bool IsOnActiveVessel { get; }

        /// <summary>The docking port modules of the part.</summary>
        public IReadOnlyList<PortPose> Ports { get; }
    }

    /// <summary>A celestial body seen from the body the active vessel orbits (the main body).</summary>
    internal sealed class BodyFacts
    {
        public BodyFacts(bool isMainBody, bool hasOrbit, bool isAboveMainBody)
        {
            IsMainBody = isMainBody;
            HasOrbit = hasOrbit;
            IsAboveMainBody = isAboveMainBody;
        }

        public bool IsMainBody { get; }

        /// <summary>False only for the root body of the system.</summary>
        public bool HasOrbit { get; }

        /// <summary>The main body orbits this body, directly or through others.</summary>
        public bool IsAboveMainBody { get; }
    }

    /// <summary>The game's target with what decides whether the game is about to drop it.</summary>
    internal sealed class CurrentTargetFacts
    {
        private CurrentTargetFacts(bool isDestroyed, bool sharesMainBodyOrbitDriver, bool isBodyAboveMainBody, bool hasTransform,
            bool isActiveTargetable, bool isOfActiveVessel, TargetIdentity identity)
        {
            IsDestroyed = isDestroyed;
            SharesMainBodyOrbitDriver = sharesMainBodyOrbitDriver;
            IsBodyAboveMainBody = isBodyAboveMainBody;
            HasTransform = hasTransform;
            IsActiveTargetable = isActiveTargetable;
            IsOfActiveVessel = isOfActiveVessel;
            Identity = identity;
        }

        /// <summary>The target object no longer exists; nothing else about it can be read.</summary>
        public static CurrentTargetFacts Destroyed() => new CurrentTargetFacts(true, false, false, false, false, false, null);

        public static CurrentTargetFacts Alive(TargetIdentity identity, bool sharesMainBodyOrbitDriver, bool isBodyAboveMainBody,
            bool hasTransform, bool isActiveTargetable, bool isOfActiveVessel)
            => new CurrentTargetFacts(false, sharesMainBodyOrbitDriver, isBodyAboveMainBody, hasTransform, isActiveTargetable,
                isOfActiveVessel, identity);

        public bool IsDestroyed { get; }

        /// <summary>The target moves by the same orbit driver as the main body.</summary>
        public bool SharesMainBodyOrbitDriver { get; }

        /// <summary>The target's orbit driver moves a celestial body that the main body orbits, directly or through others.</summary>
        public bool IsBodyAboveMainBody { get; }

        public bool HasTransform { get; }

        /// <summary>The game's answer to whether the target stays one while it belongs to the active vessel.</summary>
        public bool IsActiveTargetable { get; }

        public bool IsOfActiveVessel { get; }

        /// <summary>Null for a kind of target other than a vessel, a docking port and a celestial body.</summary>
        public TargetIdentity Identity { get; }
    }

    /// <summary>Where the target is and how it moves.</summary>
    internal sealed class TargetStateFacts
    {
        private TargetStateFacts(Vec position, Vec? portAxis, IReadOnlyList<Vec> orbitVelocities)
        {
            Position = position;
            PortAxis = portAxis;
            OrbitVelocities = orbitVelocities;
        }

        public static TargetStateFacts VesselOrBody(Vec position, IReadOnlyList<Vec> orbitVelocities)
            => new TargetStateFacts(position, null, orbitVelocities);

        public static TargetStateFacts Port(Pose node, IReadOnlyList<Vec> orbitVelocities)
            => new TargetStateFacts(node.Position, node.Axis, orbitVelocities);

        /// <summary>A vessel's reference transform, a docking port's node or a body's centre.</summary>
        public Vec Position { get; }

        /// <summary>Forward of a docking port's node; null for a vessel or a body.</summary>
        public Vec? PortAxis { get; }

        /// <summary>
        /// The orbit velocity of the target (of its vessel for a port) and of every body on the way up to the root; empty for
        /// the root body.
        /// </summary>
        public IReadOnlyList<Vec> OrbitVelocities { get; }
    }

    /// <summary>An orbit with the name of the body it goes around.</summary>
    internal sealed class OrbitFacts
    {
        public OrbitFacts(string body, OrbitTrack track)
        {
            Body = body;
            Track = track;
        }

        public string Body { get; }
        public OrbitTrack Track { get; }
    }

    /// <summary>A vessel's situation and the orbit it is on now.</summary>
    internal sealed class CraftFacts
    {
        public CraftFacts(string situation, OrbitFacts orbit)
        {
            Situation = situation;
            Orbit = orbit;
        }

        /// <summary>The name of the game's <c>Vessel.Situations</c> value.</summary>
        public string Situation { get; }

        public OrbitFacts Orbit { get; }

        public bool IsOnSurface => Situation == "LANDED" || Situation == "SPLASHED" || Situation == "PRELAUNCH";
    }

    /// <summary>A maneuver node of the active vessel.</summary>
    internal sealed class NodeFacts
    {
        public NodeFacts(double ut, OrbitFacts after)
        {
            Ut = ut;
            After = after;
        }

        public double Ut { get; }

        /// <summary>The orbit after the node as the game holds it; null when it has none.</summary>
        public OrbitFacts After { get; }
    }

    /// <summary>Which object the target is (C01-E1).</summary>
    internal sealed class TargetIdentity
    {
        private readonly string kind;
        private readonly uint? vesselId;
        private readonly uint? partId;
        private readonly int? moduleIndex;
        private readonly string body;
        private readonly string name;

        private TargetIdentity(string kind, uint? vesselId, uint? partId, int? moduleIndex, string body, string name)
        {
            this.kind = kind;
            this.vesselId = vesselId;
            this.partId = partId;
            this.moduleIndex = moduleIndex;
            this.body = body;
            this.name = name;
        }

        public static TargetIdentity Vessel(uint vesselId, string vesselName)
            => new TargetIdentity("vessel", vesselId, null, null, null, vesselName);

        public static TargetIdentity Port(uint vesselId, uint partId, int moduleIndex, string vesselName)
            => new TargetIdentity("port", vesselId, partId, moduleIndex, null, vesselName);

        public static TargetIdentity Body(string bodyName)
            => new TargetIdentity("body", null, null, null, bodyName, bodyName);

        /// <summary>A celestial body; otherwise the target is a vessel or a docking port of one.</summary>
        public bool IsBody => body != null;

        /// <summary>The C01-E1 object of an answer.</summary>
        public Dictionary<string, object> Item()
        {
            return new Dictionary<string, object>
            {
                ["kind"] = kind,
                ["vessel_id"] = vesselId,
                ["part_id"] = partId,
                ["module_index"] = moduleIndex,
                ["body"] = body,
                ["name"] = name,
            };
        }
    }

    internal sealed class PortFacts
    {
        public PortFacts(uint partId, int moduleIndex, string partName, string state, IReadOnlyList<string> nodeTypes)
        {
            PartId = partId;
            ModuleIndex = moduleIndex;
            PartName = partName;
            State = state;
            NodeTypes = nodeTypes;
        }

        public uint PartId { get; }
        public int ModuleIndex { get; }
        public string PartName { get; }
        public string State { get; }
        public IReadOnlyList<string> NodeTypes { get; }
    }
}
