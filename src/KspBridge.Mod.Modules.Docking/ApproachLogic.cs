using KspBridge.Mod.Modules.Ascent;
using KspBridge.Mod.Modules.Control;
using KspBridge.Mod.Modules.Flight;
using KspBridge.Mod.Modules.Target;
using System;

namespace KspBridge.Mod.Modules.Docking
{
    /// <summary>The relative values of one physics frame (R01 terms, and the distance to the arrival point).</summary>
    internal readonly struct ApproachValues
    {
        public ApproachValues(double distanceM, double arrivalDistanceM, double relativeSpeedMps, double closingSpeedMps)
        {
            DistanceM = distanceM;
            ArrivalDistanceM = arrivalDistanceM;
            RelativeSpeedMps = relativeSpeedMps;
            ClosingSpeedMps = closingSpeedMps;
        }

        public double DistanceM { get; }
        public double ArrivalDistanceM { get; }
        public double RelativeSpeedMps { get; }
        public double ClosingSpeedMps { get; }
    }

    /// <summary>What the step approach does on one physics frame.</summary>
    internal readonly struct ApproachTick
    {
        public ApproachTick(ApproachValues values, double throttle, bool isDone)
        {
            Values = values;
            Throttle = throttle;
            IsDone = isDone;
        }

        public ApproachValues Values { get; }
        public double Throttle { get; }

        /// <summary>The arrival condition holds and the relative speed is at most the stop speed.</summary>
        public bool IsDone { get; }
    }

    /// <summary>
    /// The step approach without the game: from where the two are and how they move, the velocity change the main engines
    /// should make and the turn that points them along it. The speed toward the arrival point is one from which the vessel
    /// can still stop after turning around.
    /// </summary>
    internal sealed class ApproachLogic
    {
        public const double StopSpeedMps = 0.5;

        /// <summary>The arrival condition of a port target, as a share of distance_m around the arrival point.</summary>
        private const double PortArrivalShare = 0.1;

        /// <summary>The share of distance_m from a target vessel at which the vessel means to stop.</summary>
        private const double VesselStopShare = 0.9;

        /// <summary>The share of the full thrust the stopping distance counts on.</summary>
        private const double BrakeShare = 0.8;

        /// <summary>Engine and control response (s) on top of the turn.</summary>
        private const double ResponseS = 1;

        /// <summary>Turn acceleration (rad/s²) assumed for a vessel that can give less.</summary>
        private const double MinTurnAcceleration = 0.01;

        /// <summary>Time (s) in which the throttle would make the velocity change left.</summary>
        private const double FadeS = 1;

        /// <summary>A velocity change above this, or above a quarter of the wanted speed when that is less, is corrected.</summary>
        private const double CorrectionMps = 0.2;

        private readonly double distanceM;
        private readonly double maxSpeedMps;
        private bool isSpeedingUp;
        private bool isCorrecting;
        private Vec? thrustDirection;

        public ApproachLogic(ApproachArgs args)
        {
            distanceM = args.DistanceM;
            maxSpeedMps = args.MaxSpeedMps;
        }

        /// <summary>The smallest distance of the frames ticked so far.</summary>
        public double MinDistanceM { get; private set; } = double.PositiveInfinity;

        public ApproachValues Measure(ApproachMotion motion)
        {
            RelativeObservation observation = RelativeObservation.Of(motion.Own, motion.OwnVelocity, motion.TargetPosition,
                motion.PortAxis, motion.TargetVelocity);
            return new ApproachValues(observation.DistanceM, (ArrivalPoint(motion) - motion.Own.Position).Length,
                observation.RelativeSpeedMps, observation.ClosingSpeedMps);
        }

        public ApproachTick Tick(ApproachMotion motion, ApproachCraft craft)
        {
            ApproachValues values = Measure(motion);
            MinDistanceM = Math.Min(MinDistanceM, values.DistanceM);

            bool hasArrived = motion.PortAxis.HasValue
                ? values.ArrivalDistanceM <= PortArrivalShare * distanceM
                : values.DistanceM <= distanceM;
            if (hasArrived && values.RelativeSpeedMps <= StopSpeedMps)
                return new ApproachTick(values, 0, true);

            Vec velocity = motion.OwnVelocity - motion.TargetVelocity;
            double speed = 0;
            Vec change = -velocity;
            if (!hasArrived)
            {
                double toGo = motion.PortAxis.HasValue ? values.ArrivalDistanceM : values.DistanceM - VesselStopShare * distanceM;
                speed = Math.Min(maxSpeedMps, StoppableSpeed(toGo, craft));
                change = ChangeToward((ArrivalPoint(motion) - motion.Own.Position).Normalized(), speed, velocity);
            }
            return new ApproachTick(values, Throttle(change, speed, craft), false);
        }

        /// <summary>
        /// The control command (x pitch, y roll, z yaw) that points the thrust along the last velocity change asked for; it only
        /// stops the turning before any was asked for.
        /// </summary>
        public Vec Steer(ApproachCraft craft)
        {
            Vec rotation = thrustDirection.HasValue
                ? AxisSteering.Rotation(craft.Thrust, thrustDirection.Value, craft.Attitude)
                : Vec.Zero;
            return AttitudeLaw.Command(rotation, craft.Attitude.Rate, craft.Torque, craft.Attitude.Inertia);
        }

        private Vec ArrivalPoint(ApproachMotion motion)
            => motion.PortAxis.HasValue
                ? motion.TargetPosition + motion.PortAxis.Value.Normalized() * distanceM
                : motion.TargetPosition;

        /// <summary>
        /// Takes away the velocity across the way to the arrival point. Along it, slows down when faster than
        /// <paramref name="speed"/>; speeds up only from below half of it, so that a vessel that has braked a little too much
        /// does not turn around for the difference.
        /// </summary>
        private Vec ChangeToward(Vec toward, double speed, Vec velocity)
        {
            double along = Vec.Dot(velocity, toward);
            if (along < 0.5 * speed)
                isSpeedingUp = true;
            else if (along >= 0.9 * speed)
                isSpeedingUp = false;

            double alongChange = along > speed || isSpeedingUp ? speed - along : 0;
            return toward * alongChange - (velocity - toward * along);
        }

        /// <summary>
        /// Thrust only while the thrust axis is within the burn gate of the change, and never more in one frame than the change
        /// left. A change too small to be worth a turn is left alone.
        /// </summary>
        private double Throttle(Vec change, double speed, ApproachCraft craft)
        {
            double start = Math.Min(CorrectionMps, 0.25 * speed);
            if (change.Length > start)
                isCorrecting = true;
            else if (change.Length <= start / 4)
                isCorrecting = false;
            if (!isCorrecting)
                return 0;

            thrustDirection = change.Normalized();
            double acceleration = craft.Thrust.Length / craft.MassT;
            if (!(acceleration > 0) || AoaLimit.AngleDeg(craft.Thrust, change) > BurnControl.GateDeg)
                return 0;
            return Math.Min(1, change.Length / (acceleration * FadeS));
        }

        /// <summary>v with v × turn time + v² / 2a = the distance to go.</summary>
        private static double StoppableSpeed(double toGoM, ApproachCraft craft)
        {
            double braking = BrakeShare * craft.Thrust.Length / craft.MassT;
            if (!(braking > 0))
                return 0;
            double lead = braking * TurnTimeS(craft);
            return Math.Sqrt(lead * lead + 2 * braking * toGoM) - lead;
        }

        /// <summary>The time to turn half a circle and settle, at the rates the attitude law asks for.</summary>
        private static double TurnTimeS(ApproachCraft craft)
        {
            VesselAttitude attitude = craft.Attitude;
            Vec thrust = AttitudeLaw.ToLocal(craft.Thrust.Normalized(), attitude.Right, attitude.Nose, attitude.Top);
            // Only the axes across the thrust turn it around.
            double acceleration = double.PositiveInfinity;
            if (Math.Abs(thrust.X) < 0.7)
                acceleration = Math.Min(acceleration, TurnAcceleration(craft.Torque.X, attitude.Inertia.X));
            if (Math.Abs(thrust.Y) < 0.7)
                acceleration = Math.Min(acceleration, TurnAcceleration(craft.Torque.Y, attitude.Inertia.Y));
            if (Math.Abs(thrust.Z) < 0.7)
                acceleration = Math.Min(acceleration, TurnAcceleration(craft.Torque.Z, attitude.Inertia.Z));
            acceleration = Math.Max(acceleration, MinTurnAcceleration);

            double turn = Math.Max(Math.PI / AttitudeLaw.MaxRate + AttitudeLaw.MaxRate / acceleration,
                2 * Math.Sqrt(Math.PI / acceleration));
            return turn + 2 * AttitudeLaw.AngleTime + ResponseS;
        }

        private static double TurnAcceleration(double torque, double inertia) => inertia > 0 ? torque / inertia : 0;
    }
}
