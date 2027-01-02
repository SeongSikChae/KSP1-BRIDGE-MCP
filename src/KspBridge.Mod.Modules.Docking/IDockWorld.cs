using KspBridge.Mod.Modules.Control;
using KspBridge.Mod.Modules.Flight;
using KspBridge.Mod.Modules.Target;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Docking
{
    /// <summary>A docking port module: what decides whether two ports can dock, and the state the game has it in.</summary>
    internal sealed class DockPort
    {
        public DockPort(object identity, string state, IReadOnlyCollection<string> nodeTypes, bool isGendered, bool isFemale,
            bool hasSnapRotation, double snapOffset)
        {
            Identity = identity;
            State = state;
            NodeTypes = nodeTypes;
            IsGendered = isGendered;
            IsFemale = isFemale;
            HasSnapRotation = hasSnapRotation;
            SnapOffset = snapOffset;
        }

        /// <summary>The game's module object.</summary>
        public object Identity { get; }

        /// <summary>The name of the current state of the port's state machine.</summary>
        public string State { get; }

        public IReadOnlyCollection<string> NodeTypes { get; }
        public bool IsGendered { get; }

        /// <summary>Counts only for a gendered port.</summary>
        public bool IsFemale { get; }

        public bool HasSnapRotation { get; }

        /// <summary>Counts only for a port with snap rotation.</summary>
        public double SnapOffset { get; }
    }

    /// <summary>The target of the active vessel as the step dock sees it.</summary>
    internal sealed class DockTarget
    {
        private DockTarget(bool isPort, bool isLoaded, DockPort port, object craft, bool isAtSameBody, bool isOnRails)
        {
            IsPort = isPort;
            IsLoaded = isLoaded;
            Port = port;
            Craft = craft;
            IsAtSameBody = isAtSameBody;
            IsOnRails = isOnRails;
        }

        /// <summary>A vessel or a celestial body.</summary>
        public static DockTarget NotAPort() => new DockTarget(false, false, null, null, false, false);

        public static DockTarget UnloadedPort() => new DockTarget(true, false, null, null, false, false);

        /// <param name="craft">The vessel that has the port.</param>
        /// <param name="isAtSameBody">That vessel orbits the body the active vessel orbits.</param>
        /// <param name="isOnRails">The game has that vessel on rails.</param>
        public static DockTarget LoadedPort(DockPort port, object craft, bool isAtSameBody, bool isOnRails)
            => new DockTarget(true, true, port, craft, isAtSameBody, isOnRails);

        public bool IsPort { get; }

        /// <summary>The vessel of the target port is loaded; false for a target that is not a port.</summary>
        public bool IsLoaded { get; }

        /// <summary>Null unless the target is a port of a loaded vessel.</summary>
        public DockPort Port { get; }

        /// <summary>Null unless the target is a port of a loaded vessel.</summary>
        public object Craft { get; }

        public bool IsAtSameBody { get; }

        /// <summary>The vessel of the target port is on rails; false unless the target is a port of a loaded vessel.</summary>
        public bool IsOnRails { get; }
    }

    /// <summary>Where the control port and the target port are and how the two vessels move, in the game's world coordinates.</summary>
    internal readonly struct DockMotion
    {
        public DockMotion(Pose own, Vec ownVelocity, Vec targetPosition, Vec portAxis, Vec targetVelocity)
        {
            Own = own;
            OwnVelocity = ownVelocity;
            TargetPosition = targetPosition;
            PortAxis = portAxis;
            TargetVelocity = targetVelocity;
        }

        /// <summary>The control port's node: its position and forward.</summary>
        public Pose Own { get; }

        public Vec OwnVelocity { get; }
        public Vec TargetPosition { get; }

        /// <summary>Forward of the target port's node.</summary>
        public Vec PortAxis { get; }

        public Vec TargetVelocity { get; }
    }

    /// <summary>What turning and translating the active vessel depend on.</summary>
    internal readonly struct DockCraft
    {
        public DockCraft(VesselAttitude attitude, Vec torque, Vec rcsForward, Vec rcsBackward)
        {
            Attitude = attitude;
            Torque = torque;
            RcsForward = rcsForward;
            RcsBackward = rcsBackward;
        }

        public VesselAttitude Attitude { get; }

        /// <summary>Available control torque (kN·m) on the reference transform's local axes.</summary>
        public Vec Torque { get; }

        /// <summary>The acceleration (m/s²) full RCS input gives toward the vessel's right (X), nose (Y) and top (Z).</summary>
        public Vec RcsForward { get; }

        /// <summary>The same toward left, tail and bottom; not negative.</summary>
        public Vec RcsBackward { get; }
    }

    /// <summary>What the step dock reads from the game and writes to it.</summary>
    internal interface IDockWorld
    {
        /// <summary>Null when the active vessel has no target as the target tools see it.</summary>
        DockTarget ReadTarget();

        /// <summary>Null when the active vessel has no such part, or that module of the part is no docking port.</summary>
        DockPort ReadControlPort(uint partId, double moduleIndex);

        /// <summary>The active vessel is landed, splashed or on the pad.</summary>
        bool ReadIsOnSurface();

        bool ReadIsControllable();

        /// <summary>The game is in physics time warp at a rate above 1.</summary>
        bool ReadIsPhysicsWarp();

        /// <summary>Only while the target is a port of a loaded vessel.</summary>
        DockMotion ReadMotion(DockPort control);

        DockCraft ReadCraft();

        /// <summary>Makes the port's part the control reference part, with the port's control transform.</summary>
        void TakeControlFrom(DockPort control);

        void TurnSasOff();

        void TurnRcsOn();

        void WriteThrottle(double throttle);
    }
}
