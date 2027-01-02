using KspBridge.Mod.Modules.Control;
using KspBridge.Mod.Modules.Flight;
using KspBridge.Mod.Modules.Target;
using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Docking.Tests
{
    /// <summary>
    /// A vessel beside a target docking port, as a point that RCS thrusters push (dropping the inputs and leaving off the
    /// thrusters RCS would) and that turns as the control command asks, no faster than the attitude law asks for. The control
    /// port sits ahead of the center of mass along its own forward. The target does not accelerate or turn. Until a test says
    /// otherwise the control port is 3 m in front of the target port and faces it.
    /// </summary>
    internal sealed class FakeDockWorld : IDockWorld
    {
        public const double FrameS = 0.02;
        public const uint PartId = 4000000001;
        public const int ModuleIndex = 2;

        /// <summary>The distance from the center of mass to the control port.</summary>
        public const double PortLeverM = 1;

        public static readonly Vec TargetAxis = new Vec(0, 1, 0);

        public readonly object ControlModule = new object();
        public readonly object TargetModule = new object();
        public readonly object TargetCraft = new object();

        // Right x nose = top, as in FakeApproachWorld; the nose looks at the target port.
        public Vec Right = new Vec(-1, 0, 0);
        public Vec Nose = new Vec(0, -1, 0);
        public Vec Top = new Vec(0, 0, 1);

        /// <summary>The control port's forward on the vessel's axes: (right, nose, top).</summary>
        public Vec PortLocal = new Vec(0, 1, 0);

        /// <summary>Position of the center of mass.</summary>
        public Vec Position = new Vec(0, 4, 0);

        public Vec Velocity = Vec.Zero;
        public Vec TargetPosition = Vec.Zero;
        public Vec TargetVelocity = Vec.Zero;

        /// <summary>Angular velocity (rad/s) on the vessel's axes: x pitch, y roll, z yaw.</summary>
        public Vec Rate = Vec.Zero;

        public double Torque = 30;
        public double Inertia = 40;

        /// <summary>Acceleration (m/s²) of a full input on every RCS axis.</summary>
        public double RcsAcceleration = 0.5;

        /// <summary>
        /// Angle (rad) by which the four thrusters in the plane of the right and nose axes are turned from those axes. The two
        /// along the top axis stay on it.
        /// </summary>
        public double ThrusterTurn;

        /// <summary>Angular acceleration (rad/s²) about the pitch axis per unit of translation input.</summary>
        public double Disturbance;

        public bool HasTarget = true;
        public bool IsTargetPort = true;
        public bool IsTargetLoaded = true;
        public bool IsAtSameBody = true;
        public bool HasControlPort = true;
        public bool IsOnSurface;
        public bool IsControllable = true;
        public bool IsPhysicsWarp;
        public bool IsTargetOnRails;
        public string ControlState = "Ready";
        public string TargetState = "Ready";
        public object TargetPortIdentity;
        public object TargetCraftIdentity;

        public IReadOnlyCollection<string> ControlSizes = new[] { "size1" };
        public IReadOnlyCollection<string> TargetSizes = new[] { "size1" };
        public bool ControlGendered;
        public bool TargetGendered;
        public bool ControlFemale;
        public bool TargetFemale;
        public bool ControlSnaps;
        public bool TargetSnaps;
        public double ControlSnapOffset = 90;
        public double TargetSnapOffset = 90;

        /// <summary>The part the game controls the vessel from, and the direction its reference transform takes.</summary>
        public object ControlReferencePart = "cockpit";

        public object ControlReferenceTransform = "cockpit transform";

        public int ControlPointWrites;
        public int SasWrites;
        public int RcsWrites;
        public readonly List<double> ThrottleWrites = new List<double>();

        public FakeDockWorld()
        {
            TargetPortIdentity = TargetModule;
            TargetCraftIdentity = TargetCraft;
        }

        public Vec PortForward => (Right * PortLocal.X + Nose * PortLocal.Y + Top * PortLocal.Z).Normalized();

        public Vec NodePosition => Position + PortForward * PortLeverM;

        /// <summary>Puts the control port at a point seen from the target port.</summary>
        public void PlacePort(double axialM, double lateralM)
            => Position = TargetPosition + TargetAxis * axialM + new Vec(1, 0, 0) * lateralM - PortForward * PortLeverM;

        /// <summary>Turns the whole vessel about a world axis through its center of mass.</summary>
        public void Turn(Vec axis, double angle)
        {
            Vec unit = axis.Normalized();
            Right = Turned(Right, unit, angle);
            Nose = Turned(Nose, unit, angle);
            Top = Turned(Top, unit, angle);
        }

        public DockValues Values => DockLogic.Measure(ReadMotion(null));

        public DockTarget ReadTarget()
        {
            if (!HasTarget)
                return null;
            if (!IsTargetPort)
                return DockTarget.NotAPort();
            if (!IsTargetLoaded)
                return DockTarget.UnloadedPort();
            DockPort port = new DockPort(TargetPortIdentity, TargetState, TargetSizes, TargetGendered, TargetFemale, TargetSnaps,
                TargetSnapOffset);
            return DockTarget.LoadedPort(port, TargetCraftIdentity, IsAtSameBody, IsTargetOnRails);
        }

        public DockPort ReadControlPort(uint partId, double moduleIndex)
            => HasControlPort && partId == PartId && moduleIndex == ModuleIndex
                ? new DockPort(ControlModule, ControlState, ControlSizes, ControlGendered, ControlFemale, ControlSnaps,
                    ControlSnapOffset)
                : null;

        public bool ReadIsOnSurface() => IsOnSurface;

        public bool ReadIsControllable() => IsControllable;

        public bool ReadIsPhysicsWarp() => IsPhysicsWarp;

        public DockMotion ReadMotion(DockPort control)
            => new DockMotion(new Pose(NodePosition, PortForward), Velocity, TargetPosition, TargetAxis, TargetVelocity);

        public DockCraft ReadCraft()
        {
            VesselAttitude attitude = new VesselAttitude
            {
                Right = Right,
                Nose = Nose,
                Top = Top,
                Rate = Rate,
                Inertia = new Vec(Inertia, Inertia, Inertia),
            };
            Vec rcs = new Vec(RcsAcceleration, RcsAcceleration, RcsAcceleration);
            return new DockCraft(attitude, new Vec(Torque, Torque, Torque), rcs, rcs);
        }

        public void TakeControlFrom(DockPort control)
        {
            ControlPointWrites++;
            ControlReferencePart = "part of the control port";
            ControlReferenceTransform = control.Identity;
        }

        public void TurnSasOff() => SasWrites++;

        public void TurnRcsOn() => RcsWrites++;

        public void WriteThrottle(double throttle) => ThrottleWrites.Add(throttle);

        /// <summary>The translation input of a control state as a direction in the world.</summary>
        public Vec InputOf(FlightCtrlState state) => Right * -state.X + Nose * -state.Z + Top * state.Y;

        /// <summary>One physics frame with what the step wrote to the controls.</summary>
        public void Advance(FlightCtrlState state)
        {
            Vec thrust = Thrust(new Vec(-Taken(state.X), -Taken(state.Z), Taken(state.Y)));
            Vec input = Right * thrust.X + Nose * thrust.Y + Top * thrust.Z;
            Velocity += input * (RcsAcceleration * FrameS);
            Position += Velocity * FrameS;
            TargetPosition += TargetVelocity * FrameS;

            // A command c gives the torque -c times the available torque on its axis (AttitudeLaw).
            Rate -= new Vec(state.pitch, state.roll, state.yaw) * (Torque / Inertia * FrameS);
            Rate += new Vec(Disturbance * input.Length * FrameS, 0, 0);
            if (Rate.Length > AttitudeLaw.MaxRate)
                Rate = Rate.Normalized() * AttitudeLaw.MaxRate;
            // The local axes are (right, nose, -top), a mirror of the world's handedness here, so the turn goes backwards.
            Vec turn = Right * Rate.X + Nose * Rate.Y - Top * Rate.Z;
            if (turn.Length > 0)
                Turn(turn, -Rate.Length * FrameS);
        }

        private static float Taken(float input) => Math.Abs(input) < 0.05f ? 0 : input;

        /// <summary>
        /// What the thrusters give for an input on the vessel's axes (right, nose, top), in the input's units. Of the two
        /// thrusters on a line only the one facing the input has a share of it, and it stays off at a share of 0.05 or less.
        /// </summary>
        private Vec Thrust(Vec input)
        {
            double cos = Math.Cos(ThrusterTurn);
            double sin = Math.Sin(ThrusterTurn);
            Vec thrust = Vec.Zero;
            foreach (Vec line in new[] { new Vec(cos, sin, 0), new Vec(-sin, cos, 0), new Vec(0, 0, 1) })
            {
                double share = Vec.Dot(input, line);
                if ((float)Math.Abs(share) > 0.05f)
                    thrust += line * Math.Max(-1, Math.Min(1, share));
            }
            return thrust;
        }

        private static Vec Turned(Vec v, Vec axis, double angle)
            => v * Math.Cos(angle) + AttitudeLaw.Cross(axis, v) * Math.Sin(angle)
                + axis * (Vec.Dot(axis, v) * (1 - Math.Cos(angle)));
    }
}
