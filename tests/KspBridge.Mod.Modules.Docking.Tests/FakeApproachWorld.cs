using KspBridge.Mod.Core;
using KspBridge.Mod.Modules.Control;
using KspBridge.Mod.Modules.Flight;
using KspBridge.Mod.Modules.Target;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Docking.Tests
{
    /// <summary>
    /// A vessel in space beside its target, as a point that its main engines push along a fixed axis of the vessel and that turns
    /// as the control command asks, no faster than the attitude law asks for. The target does not accelerate. Until a test says
    /// otherwise the target is a vessel 200 m ahead of a vessel at rest with one engine along its nose.
    /// </summary>
    internal sealed class FakeApproachWorld : IApproachWorld
    {
        public const double FrameS = 0.02;

        private static readonly Vec FirstAcross = new Vec(1, 0, 0);

        public Vec Position = Vec.Zero;
        public Vec Velocity = Vec.Zero;
        public Vec TargetPosition = new Vec(0, 200, 0);
        public Vec TargetVelocity = Vec.Zero;
        public Vec? PortAxis;

        /// <summary>The target as the game tells it; null for none.</summary>
        public ApproachTarget Target = Craft(new object());

        public bool IsOnSurface;
        public bool IsControllable = true;
        public bool HasRunningEngine = true;

        public double MassT = 10;
        public double ThrustKn = 100;

        /// <summary>The thrust axis of the vessel on its own axes: (right, nose, top).</summary>
        public Vec ThrustLocal = new Vec(0, 1, 0);

        public Vec Right = FirstAcross;
        public Vec Nose = new Vec(0, 1, 0);
        public Vec Top = new Vec(0, 0, 1);

        /// <summary>Angular velocity (rad/s) on the vessel's axes: x pitch, y roll, z yaw.</summary>
        public Vec Rate = Vec.Zero;

        public double Torque = 30;
        public double Inertia = 40;

        public double Throttle;
        public readonly List<double> ThrottleWrites = new List<double>();
        public int SasWrites;
        public int CutRegistrations;

        public static ApproachTarget Craft(object identity) => ApproachTarget.Craft(identity, true, true, false);

        public Vec Thrust => (Right * ThrustLocal.X + Nose * ThrustLocal.Y + Top * ThrustLocal.Z).Normalized() * ThrustKn;

        public double Distance => (TargetPosition - Position).Length;

        public double RelativeSpeed => (Velocity - TargetVelocity).Length;

        public double ClosingSpeed => Vec.Dot(Velocity - TargetVelocity, (TargetPosition - Position).Normalized());

        public ApproachTarget ReadTarget() => Target;

        public bool ReadIsOnSurface() => IsOnSurface;

        public bool ReadIsControllable() => IsControllable;

        public bool ReadHasRunningEngine() => HasRunningEngine;

        public ApproachMotion ReadMotion()
            => new ApproachMotion(new Pose(Position, Nose), Velocity, TargetPosition, PortAxis, TargetVelocity);

        public ApproachCraft ReadCraft()
        {
            VesselAttitude attitude = new VesselAttitude
            {
                Frame = new FlightFrame { Up = new Vec(0, 0, 1), North = new Vec(0, 1, 0), East = new Vec(1, 0, 0) },
                Right = Right,
                Nose = Nose,
                Top = Top,
                Rate = Rate,
                Inertia = new Vec(Inertia, Inertia, Inertia),
            };
            return new ApproachCraft(attitude, new Vec(Torque, Torque, Torque), HasRunningEngine ? Thrust : Vec.Zero, MassT);
        }

        public void TurnSasOff() => SasWrites++;

        public void WriteThrottle(double throttle)
        {
            Throttle = throttle;
            ThrottleWrites.Add(throttle);
        }

        public void CutThrottleAtEnd(IPlanScope plan) => CutRegistrations++;

        /// <summary>One physics frame with the given control command (x pitch, y roll, z yaw).</summary>
        public void Advance(Vec command)
        {
            Vec acceleration = Thrust * (Throttle / MassT);
            Velocity += acceleration * FrameS;
            Position += Velocity * FrameS;
            TargetPosition += TargetVelocity * FrameS;

            // A command c gives the torque -c times the available torque on its axis (AttitudeLaw).
            Rate -= command * (Torque / Inertia * FrameS);
            if (Rate.Length > AttitudeLaw.MaxRate)
                Rate = Rate.Normalized() * AttitudeLaw.MaxRate;
            // The local axes are (right, nose, -top), a mirror of the world's handedness here, so the turn goes backwards.
            Turn(Right * Rate.X + Nose * Rate.Y - Top * Rate.Z, -Rate.Length * FrameS);
        }

        private void Turn(Vec axis, double angle)
        {
            if (angle == 0)
                return;
            Vec unit = axis.Normalized();
            Right = Turned(Right, unit, angle);
            Nose = Turned(Nose, unit, angle);
            Top = Turned(Top, unit, angle);
        }

        private static Vec Turned(Vec v, Vec axis, double angle)
            => v * System.Math.Cos(angle) + AttitudeLaw.Cross(axis, v) * System.Math.Sin(angle)
                + axis * (Vec.Dot(axis, v) * (1 - System.Math.Cos(angle)));
    }
}
