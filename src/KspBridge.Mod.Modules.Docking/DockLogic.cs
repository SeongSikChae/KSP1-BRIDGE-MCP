using KspBridge.Mod.Modules.Control;
using KspBridge.Mod.Modules.Flight;
using KspBridge.Mod.Modules.Target;
using System;

namespace KspBridge.Mod.Modules.Docking
{
    /// <summary>The control port seen from the target port on one physics frame (R01 terms).</summary>
    internal readonly struct DockValues
    {
        public DockValues(double axialDistanceM, double lateralOffsetM, double axisAngleDeg, double closingSpeedMps,
            double relativeSpeedMps)
        {
            AxialDistanceM = axialDistanceM;
            LateralOffsetM = lateralOffsetM;
            AxisAngleDeg = axisAngleDeg;
            ClosingSpeedMps = closingSpeedMps;
            RelativeSpeedMps = relativeSpeedMps;
        }

        public double AxialDistanceM { get; }
        public double LateralOffsetM { get; }
        public double AxisAngleDeg { get; }
        public double ClosingSpeedMps { get; }
        public double RelativeSpeedMps { get; }
    }

    /// <summary>What the step dock puts on the controls on one frame.</summary>
    internal readonly struct DockSteering
    {
        public DockSteering(Vec rotation, Vec translation)
        {
            Rotation = rotation;
            Translation = translation;
        }

        /// <summary>x pitch, y roll, z yaw.</summary>
        public Vec Rotation { get; }

        /// <summary>RCS input toward the vessel's right (X), nose (Y) and top (Z).</summary>
        public Vec Translation { get; }
    }

    /// <summary>
    /// The step dock without the game. It turns the control port to face the target port, and asks RCS for a velocity that
    /// takes away the lateral offset and brings the port in along the target port's axis, slowly enough to be at the final
    /// speed 1 m from the port. The translation input is limited as the attitude error it may cause grows.
    /// </summary>
    internal sealed class DockLogic
    {
        /// <summary>The last stretch: an axial distance of at most this.</summary>
        public const double FinalDistanceM = 1;

        public const double AlignedAngleDeg = 3;
        public const double AlignedOffsetM = 0.05;

        /// <summary>
        /// The smallest translation input component other than zero. A thruster fires only when its share of the input is above
        /// 0.05, and one turned 45 degrees from the input's axis gets 0.71 of it.
        /// </summary>
        public const double MinInput = 0.08;

        /// <summary>Time (s) in which the input would make the velocity change left.</summary>
        private const double VelocityTimeS = 0.5;

        /// <summary>Time (s) in which the lateral offset would be closed at the wanted speed.</summary>
        private const double LateralTimeS = 2;

        /// <summary>
        /// The share of the reachable acceleration that braking counts on. It is this small because braking tilts the vessel,
        /// so the input limit can drop a lot after the point to start braking has been chosen.
        /// </summary>
        private const double BrakeShare = 0.1;

        /// <summary>The slowing down ends this far before the last stretch.</summary>
        private const double BrakeMarginM = 0.2;

        /// <summary>The time (s) the speed lags behind the wanted one while slowing down.</summary>
        private const double BrakeLeadS = 1;

        private const double PhysicsFrameS = 0.02;

        /// <summary>
        /// The input limit rises while the attitude error, carried on at its rate of growth for <see cref="AngleLeadS"/>, stays
        /// within this. Beyond it the limit shrinks while the error grows or is stuck.
        /// </summary>
        private const double GuardAngleDeg = 1.2;

        /// <summary>The attitude follows the torque the translation causes with a delay.</summary>
        private const double AngleLeadS = 2;

        private const double ChangeSmoothingS = 0.2;
        private const double GrowingDegPerS = 0.05;
        private const double ShrinkingDegPerS = 0.2;

        /// <summary>An error that stays put this long (s) counts like one that grows; a turn takes a moment to begin.</summary>
        private const double StallS = 2;

        private const double LimitFallS = 0.3;
        private const double LimitRisePerS = 0.2;

        /// <summary>An axis with a smaller share of a direction does not bound the acceleration along it.</summary>
        private const double MinShare = 0.1;

        /// <summary>Added to an input that cancels another, so that rounding cannot leave a rest of it.</summary>
        private const double RoundingMargin = 1e-6;

        private readonly double maxSpeedMps;
        private readonly double finalSpeedMps;
        private double inputLimit = 1;
        private double stalledS;
        private double? lastUt;
        private double lastAngleDeg;
        private double smoothedChange;

        public DockLogic(DockArgs args)
        {
            maxSpeedMps = args.MaxSpeedMps;
            finalSpeedMps = args.FinalSpeedMps;
        }

        public static DockValues Measure(DockMotion motion)
        {
            RelativeObservation observation = RelativeObservation.Of(motion.Own, motion.OwnVelocity, motion.TargetPosition,
                motion.PortAxis, motion.TargetVelocity);
            return new DockValues(observation.Port.AxialDistanceM, observation.Port.LateralOffsetM, observation.Port.AxisAngleDeg,
                observation.ClosingSpeedMps, observation.RelativeSpeedMps);
        }

        /// <param name="ut">Game time now; the input limit follows how the attitude error changes over it.</param>
        public DockSteering Steer(DockMotion motion, DockCraft craft, double ut)
        {
            DockValues values = Measure(motion);
            LimitInput(values.AxisAngleDeg, ut);

            VesselAttitude attitude = craft.Attitude;
            Vec axis = motion.PortAxis.Normalized();
            Vec rotation = AxisSteering.Rotation(motion.Own.Axis, -axis, attitude);
            Vec command = AttitudeLaw.Command(rotation, attitude.Rate, craft.Torque, attitude.Inertia);

            bool isFinal = values.AxialDistanceM <= FinalDistanceM;
            bool mustWait = isFinal
                && !(values.AxisAngleDeg <= AlignedAngleDeg && values.LateralOffsetM <= AlignedOffsetM);
            Vec change = WantedVelocity(motion, craft, values.AxialDistanceM, mustWait) - (motion.OwnVelocity - motion.TargetVelocity);
            Vec input = Input(OnBody(change, attitude), craft);
            if (mustWait)
                input = WithoutApproach(input, -OnBody(axis, attitude), craft);
            return new DockSteering(command, input);
        }

        /// <summary>The velocity relative to the target that the input works toward.</summary>
        private Vec WantedVelocity(DockMotion motion, DockCraft craft, double axialM, bool mustWait)
        {
            Vec axis = motion.PortAxis.Normalized();
            Vec offset = motion.Own.Position - motion.TargetPosition;
            Vec lateral = offset - axis * Vec.Dot(offset, axis);
            Vec velocity = motion.OwnVelocity - motion.TargetVelocity;

            double limit = SpeedLimit(axialM, Math.Max(0, -Vec.Dot(velocity, axis)), OnBody(axis, craft.Attitude), craft);
            double offsetM = lateral.Length;
            double braking = BrakeShare * Reachable(OnBody(-lateral.Normalized(), craft.Attitude), craft);
            double lateralSpeed = Math.Min(offsetM / LateralTimeS, Math.Sqrt(2 * braking * offsetM));

            Vec wanted = -lateral.Normalized() * lateralSpeed - axis * (mustWait ? 0 : limit);
            return wanted.Length > limit ? wanted.Normalized() * limit : wanted;
        }

        /// <summary>
        /// The speed allowed at this axial distance: the final speed on the last stretch, and before it one from which the
        /// vessel can slow down to the final speed in time.
        /// </summary>
        private double SpeedLimit(double axialM, double approachMps, Vec away, DockCraft craft)
        {
            if (axialM <= FinalDistanceM)
                return finalSpeedMps;
            double toGo = Math.Max(0, axialM - FinalDistanceM - BrakeMarginM - BrakeLeadS * approachMps);
            double braking = BrakeShare * Reachable(away, craft);
            return Math.Min(maxSpeedMps, Math.Sqrt(finalSpeedMps * finalSpeedMps + 2 * braking * toGo));
        }

        /// <summary>The largest acceleration along a direction (on the vessel's axes) that the limited input gives.</summary>
        private double Reachable(Vec direction, DockCraft craft)
        {
            double share = double.PositiveInfinity;
            for (int axis = 0; axis < 3; axis++)
            {
                double part = At(direction, axis);
                if (Math.Abs(part) >= MinShare)
                    share = Math.Min(share, Acceleration(craft, axis, part) / Math.Abs(part));
            }
            return double.IsPositiveInfinity(share) ? 0 : inputLimit * share;
        }

        /// <summary>
        /// The input that would make the velocity change in <see cref="VelocityTimeS"/>, scaled into the input limit. A
        /// component below <see cref="MinInput"/> becomes it while that does not overshoot the change, and zero otherwise.
        /// </summary>
        private Vec Input(Vec change, DockCraft craft)
        {
            double[] input = new double[3];
            double largest = 0;
            for (int axis = 0; axis < 3; axis++)
            {
                double acceleration = Acceleration(craft, axis, At(change, axis));
                input[axis] = acceleration > 0 ? At(change, axis) / (VelocityTimeS * acceleration) : 0;
                largest = Math.Max(largest, Math.Abs(input[axis]));
            }

            double scale = largest > inputLimit ? inputLimit / largest : 1;
            for (int axis = 0; axis < 3; axis++)
            {
                input[axis] *= scale;
                if (Math.Abs(input[axis]) >= MinInput)
                    continue;
                double step = MinInput * Acceleration(craft, axis, At(change, axis)) * PhysicsFrameS;
                input[axis] = Math.Abs(At(change, axis)) > step ? Math.Sign(At(change, axis)) * MinInput : 0;
            }
            return Written(input[0], input[1], input[2]);
        }

        /// <summary>
        /// The input with nothing left of it, or of the acceleration it gives, toward the target port. The axis closest to the
        /// port's axis pushes back against what the other two bring along; when it cannot, they are left out.
        /// </summary>
        /// <param name="toward">The direction into the target port, on the vessel's axes.</param>
        private Vec WithoutApproach(Vec input, Vec toward, DockCraft craft)
        {
            double[] parts = { input.X, input.Y, input.Z };
            int main = 0;
            for (int axis = 1; axis < 3; axis++)
                if (Math.Abs(At(toward, axis)) > Math.Abs(At(toward, main)))
                    main = axis;

            double rest = 0;
            double restPush = 0;
            double whole = 0;
            double wholePush = 0;
            for (int axis = 0; axis < 3; axis++)
            {
                double part = parts[axis] * At(toward, axis);
                double push = part * Acceleration(craft, axis, parts[axis]);
                whole += part;
                wholePush += push;
                if (axis == main)
                    continue;
                rest += part;
                restPush += push;
            }
            if (whole <= 0 && wholePush <= 0)
                return input;

            double share = Math.Abs(At(toward, main));
            double away = -Math.Sign(At(toward, main));
            double backPush = Acceleration(craft, main, away) * share;
            double needed = Math.Max(0, rest / share);
            if (restPush > 0)
                needed = Math.Max(needed, backPush > 0 ? restPush / backPush : double.PositiveInfinity);
            if (needed > 0)
                needed = Math.Max(MinInput, needed + RoundingMargin);

            if (needed <= inputLimit)
                parts[main] = away * needed;
            else
                for (int axis = 0; axis < 3; axis++)
                    if (parts[axis] * At(toward, axis) > 0)
                        parts[axis] = 0;
            return Written(parts[0], parts[1], parts[2]);
        }

        private void LimitInput(double angleDeg, double ut)
        {
            double elapsed = lastUt.HasValue ? ut - lastUt.Value : 0;
            if (lastUt.HasValue && !(elapsed > 0))
                return;
            if (elapsed > 0)
            {
                double change = (angleDeg - lastAngleDeg) / elapsed;
                smoothedChange += (change - smoothedChange) * Math.Min(1, elapsed / ChangeSmoothingS);
                bool isStuck = angleDeg > GuardAngleDeg && smoothedChange > -ShrinkingDegPerS;
                stalledS = isStuck ? stalledS + elapsed : 0;
                if (angleDeg + Math.Max(0, smoothedChange) * AngleLeadS <= GuardAngleDeg)
                    inputLimit = Math.Min(1, inputLimit + LimitRisePerS * elapsed);
                else if (smoothedChange > GrowingDegPerS || stalledS > StallS)
                    inputLimit = Math.Max(MinInput, inputLimit * Math.Exp(-elapsed / LimitFallS));
            }
            lastUt = ut;
            lastAngleDeg = angleDeg;
        }

        /// <summary>The control state holds floats; the checks on the input are made on the values it will hold.</summary>
        private static Vec Written(double x, double y, double z) => new Vec((float)x, (float)y, (float)z);

        private static Vec OnBody(Vec world, VesselAttitude attitude)
            => new Vec(Vec.Dot(world, attitude.Right), Vec.Dot(world, attitude.Nose), Vec.Dot(world, attitude.Top));

        private static double At(Vec v, int axis) => axis == 0 ? v.X : axis == 1 ? v.Y : v.Z;

        private static double Acceleration(DockCraft craft, int axis, double direction)
            => At(direction < 0 ? craft.RcsBackward : craft.RcsForward, axis);
    }
}
