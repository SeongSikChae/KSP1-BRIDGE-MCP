using KspBridge.Mod.Modules.Flight;
using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Target
{
    /// <summary>How far the active vessel is from its target and how it moves relative to it (C01-E2).</summary>
    public sealed class RelativeObservation
    {
        private RelativeObservation(double distanceM, double relativeSpeedMps, double closingSpeedMps, PortOffset port)
        {
            DistanceM = distanceM;
            RelativeSpeedMps = relativeSpeedMps;
            ClosingSpeedMps = closingSpeedMps;
            Port = port;
        }

        public double DistanceM { get; }
        public double RelativeSpeedMps { get; }

        /// <summary>Positive while the two come closer; zero at distance zero.</summary>
        public double ClosingSpeedMps { get; }

        /// <summary>Null unless the target is a docking port.</summary>
        public PortOffset Port { get; }

        /// <param name="own">Own reference point and axis.</param>
        /// <param name="targetPortAxis">Forward of the target docking port's node; null for a target that is not a port.</param>
        public static RelativeObservation Of(Pose own, Vec ownVelocity, Vec targetPosition, Vec? targetPortAxis, Vec targetVelocity)
        {
            Vec toTarget = targetPosition - own.Position;
            Vec relativeVelocity = ownVelocity - targetVelocity;
            PortOffset port = targetPortAxis.HasValue
                ? PortOffset.Of(own, new Pose(targetPosition, targetPortAxis.Value))
                : null;
            return new RelativeObservation(toTarget.Length, relativeVelocity.Length,
                Vec.Dot(relativeVelocity, toTarget.Normalized()), port);
        }

        /// <summary>The velocity relative to the root body of the system.</summary>
        /// <param name="orbitVelocities">
        /// The object's orbit velocity and that of every body on the way up to the root; empty for the root body.
        /// </param>
        internal static Vec AbsoluteVelocity(IReadOnlyList<Vec> orbitVelocities)
        {
            Vec sum = Vec.Zero;
            foreach (Vec velocity in orbitVelocities)
                sum += velocity;
            return sum;
        }
    }

    /// <summary>Where the own reference point and axis are, seen from the axis of the target docking port.</summary>
    public sealed class PortOffset
    {
        private PortOffset(double axialDistanceM, double lateralOffsetM, double axisAngleDeg)
        {
            AxialDistanceM = axialDistanceM;
            LateralOffsetM = lateralOffsetM;
            AxisAngleDeg = axisAngleDeg;
        }

        /// <summary>Along the port's axis; positive in front of the port.</summary>
        public double AxialDistanceM { get; }

        /// <summary>Distance from the line of the port's axis.</summary>
        public double LateralOffsetM { get; }

        /// <summary>Between the own axis and the reverse of the port's axis: 0 when the two face each other, up to 180.</summary>
        public double AxisAngleDeg { get; }

        public static PortOffset Of(Pose own, Pose targetPort)
        {
            Vec fromPort = own.Position - targetPort.Position;
            Vec axis = targetPort.Axis.Normalized();
            double axial = Vec.Dot(fromPort, axis);
            double cosine = Vec.Dot(own.Axis.Normalized(), -axis);
            double angle = Math.Acos(Math.Max(-1, Math.Min(1, cosine))) * 180 / Math.PI;
            return new PortOffset(axial, (fromPort - axial * axis).Length, angle);
        }

        /// <summary>The port object of an answer.</summary>
        internal Dictionary<string, object> Item()
        {
            return new Dictionary<string, object>
            {
                ["axial_distance_m"] = AxialDistanceM,
                ["lateral_offset_m"] = LateralOffsetM,
                ["axis_angle_deg"] = AxisAngleDeg,
            };
        }
    }
}
