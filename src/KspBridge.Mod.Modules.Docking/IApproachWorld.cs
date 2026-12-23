using KspBridge.Mod.Core;
using KspBridge.Mod.Modules.Control;
using KspBridge.Mod.Modules.Flight;
using KspBridge.Mod.Modules.Target;

namespace KspBridge.Mod.Modules.Docking
{
    /// <summary>The target of the step approach: what decides whether the step can go on with it.</summary>
    internal sealed class ApproachTarget
    {
        private ApproachTarget(object identity, bool isLoaded, bool isAtSameBody, bool isOnSurface)
        {
            Identity = identity;
            IsLoaded = isLoaded;
            IsAtSameBody = isAtSameBody;
            IsOnSurface = isOnSurface;
        }

        public static ApproachTarget Body() => new ApproachTarget(null, false, false, false);

        /// <param name="identity">The game object targeted: the vessel, or the docking port module.</param>
        /// <param name="isLoaded">The target vessel is loaded.</param>
        /// <param name="isAtSameBody">The target vessel orbits the body the active vessel orbits.</param>
        /// <param name="isOnSurface">The target vessel is landed, splashed or on the pad.</param>
        public static ApproachTarget Craft(object identity, bool isLoaded, bool isAtSameBody, bool isOnSurface)
            => new ApproachTarget(identity, isLoaded, isAtSameBody, isOnSurface);

        /// <summary>Null for a celestial body; otherwise a vessel or a docking port of one.</summary>
        public object Identity { get; }

        public bool IsBody => Identity == null;
        public bool IsLoaded { get; }
        public bool IsAtSameBody { get; }
        public bool IsOnSurface { get; }
    }

    /// <summary>Where the two are and how they move, in the game's world coordinates.</summary>
    internal readonly struct ApproachMotion
    {
        public ApproachMotion(Pose own, Vec ownVelocity, Vec targetPosition, Vec? portAxis, Vec targetVelocity)
        {
            Own = own;
            OwnVelocity = ownVelocity;
            TargetPosition = targetPosition;
            PortAxis = portAxis;
            TargetVelocity = targetVelocity;
        }

        /// <summary>Own reference point and axis of the target tools.</summary>
        public Pose Own { get; }

        public Vec OwnVelocity { get; }
        public Vec TargetPosition { get; }

        /// <summary>Forward of the target docking port; null when the target is a vessel.</summary>
        public Vec? PortAxis { get; }

        public Vec TargetVelocity { get; }
    }

    /// <summary>What turning and thrusting the active vessel depend on.</summary>
    internal readonly struct ApproachCraft
    {
        public ApproachCraft(VesselAttitude attitude, Vec torque, Vec thrust, double massT)
        {
            Attitude = attitude;
            Torque = torque;
            Thrust = thrust;
            MassT = massT;
        }

        public VesselAttitude Attitude { get; }

        /// <summary>Available control torque (kN·m) on the reference transform's local axes.</summary>
        public Vec Torque { get; }

        /// <summary>The full thrust (kN, vacuum) of the running engines summed as a world vector: the way it pushes the vessel.</summary>
        public Vec Thrust { get; }

        public double MassT { get; }
    }

    /// <summary>What the step approach reads from the game and writes to it.</summary>
    internal interface IApproachWorld
    {
        /// <summary>Null when the active vessel has no target as the target tools see it.</summary>
        ApproachTarget ReadTarget();

        /// <summary>The active vessel is landed, splashed or on the pad.</summary>
        bool ReadIsOnSurface();

        bool ReadIsControllable();

        bool ReadHasRunningEngine();

        /// <summary>Only while the target is a vessel or a docking port.</summary>
        ApproachMotion ReadMotion();

        ApproachCraft ReadCraft();

        void TurnSasOff();

        void WriteThrottle(double throttle);

        /// <summary>
        /// Has the throttle set to 0 when <paramref name="plan"/> ends for a reason ThrottleRule.ShouldCut cuts for and the active
        /// vessel is still the same (not on docked, a vessel or scene change, a new flight or a destroyed vessel).
        /// </summary>
        void CutThrottleAtEnd(IPlanScope plan);
    }
}
