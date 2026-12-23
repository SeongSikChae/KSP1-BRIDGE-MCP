using KspBridge.Mod.Modules.Flight;
using System;

namespace KspBridge.Mod.Modules.Target
{
    public enum ActiveTargetKind
    {
        Vessel,

        /// <summary>A docking port of a vessel.</summary>
        Port,

        /// <summary>A celestial body.</summary>
        Body,
    }

    /// <summary>The target of the active vessel with the game objects it names; used only within the call that read it.</summary>
    public sealed class ActiveTarget
    {
        private ActiveTarget(ActiveTargetKind kind, Vessel vessel, ModuleDockingNode port)
        {
            Kind = kind;
            Vessel = vessel;
            Port = port;
        }

        internal static ActiveTarget OfVessel(Vessel vessel) => new ActiveTarget(ActiveTargetKind.Vessel, vessel, null);

        internal static ActiveTarget OfPort(ModuleDockingNode port) => new ActiveTarget(ActiveTargetKind.Port, port.vessel, port);

        internal static ActiveTarget OfBody() => new ActiveTarget(ActiveTargetKind.Body, null, null);

        public ActiveTargetKind Kind { get; }

        /// <summary>The target vessel, or the vessel of the target docking port; null for a celestial body.</summary>
        public Vessel Vessel { get; }

        /// <summary>The target docking port; null for a vessel or a celestial body.</summary>
        public ModuleDockingNode Port { get; }
    }

    /// <summary>Where the target is and how it moves, in the game's world coordinates.</summary>
    public readonly struct TargetMotion
    {
        internal TargetMotion(Vec position, Vec? portAxis, Vec velocity)
        {
            Position = position;
            PortAxis = portAxis;
            Velocity = velocity;
        }

        /// <summary>A vessel's reference transform, a docking port's node or a body's centre.</summary>
        public Vec Position { get; }

        /// <summary>Forward of a docking port's node; null for a vessel or a body.</summary>
        public Vec? PortAxis { get; }

        /// <summary>The velocity relative to the root body of the system.</summary>
        public Vec Velocity { get; }
    }

    /// <summary>The target as the other modules read it.</summary>
    public static class TargetAccess
    {
        /// <summary>A game orbit as the closest approach search reads it, positions relative to the body it goes around.</summary>
        public static OrbitTrack Track(Orbit orbit)
        {
            bool isOpen = !(orbit.eccentricity < 1);
            double now = Planetarium.GetUniversalTime();
            return new OrbitTrack(
                ut =>
                {
                    orbit.GetOrbitalStateVectorsAtUT(ut, out Orbit.State state);
                    return new OrbitState(
                        new Vec(state.pos.x, state.pos.y, state.pos.z), new Vec(state.vel.x, state.vel.y, state.vel.z));
                },
                orbit.PeR,
                isOpen ? double.PositiveInfinity : orbit.ApR,
                isOpen ? (double?)null : orbit.period,
                // getObtAtUT is the time since a periapsis.
                now - orbit.getObtAtUT(now),
                orbit.referenceBody.gravParameter);
        }

        /// <summary>Null when the active vessel has no target as the target tools see it (<see cref="CurrentTarget.Read"/>).</summary>
        public static ActiveTarget Read(Vessel active)
        {
            if (CurrentTarget.Read(new GameTargetWorld(active)) == null)
                return null;
            switch (FlightGlobals.fetch.VesselTarget)
            {
                case Vessel vessel:
                    return ActiveTarget.OfVessel(vessel);
                case ModuleDockingNode port:
                    return ActiveTarget.OfPort(port);
                case CelestialBody _:
                    return ActiveTarget.OfBody();
                default:
                    throw new InvalidOperationException("The target is not a vessel, a docking port or a celestial body.");
            }
        }

        /// <summary>Only while <see cref="Read"/> gives a target.</summary>
        public static TargetMotion ReadMotion(Vessel active)
        {
            TargetStateFacts state = new GameTargetWorld(active).ReadTargetState();
            return new TargetMotion(state.Position, state.PortAxis, RelativeObservation.AbsoluteVelocity(state.OrbitVelocities));
        }

        /// <summary>The velocity relative to the root body of the system.</summary>
        public static Vec AbsoluteVelocity(Vessel vessel)
            => RelativeObservation.AbsoluteVelocity(new GameTargetWorld(vessel).ReadActiveOrbitVelocities());

        /// <summary>The own reference point and axis of the target tools (<see cref="SelfReference.Choose"/>).</summary>
        public static Pose ReadOwnPose(Vessel active)
            => SelfReference.Choose(new GameTargetWorld(active).ReadOwnControl());
    }
}
