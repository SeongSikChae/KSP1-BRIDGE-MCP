using KspBridge.Mod.Modules.Control;
using KspBridge.Mod.Modules.Flight;
using System;

namespace KspBridge.Mod.Modules.Docking
{
    /// <summary>Turns any axis of the vessel, not only the nose, onto a wanted direction.</summary>
    internal static class AxisSteering
    {
        private const double Degenerate = 1e-9;

        /// <summary>
        /// The rotation (rad, on the reference transform's local axes, as <see cref="AttitudeLaw.Command"/> takes its error) that
        /// turns <paramref name="axis"/> onto <paramref name="wanted"/>; both are world vectors. It does not turn about the axis
        /// itself. Zero when either vector is zero.
        /// </summary>
        public static Vec Rotation(Vec axis, Vec wanted, VesselAttitude attitude)
        {
            Vec from = AttitudeLaw.ToLocal(axis, attitude.Right, attitude.Nose, attitude.Top).Normalized();
            Vec to = AttitudeLaw.ToLocal(wanted, attitude.Right, attitude.Nose, attitude.Top).Normalized();
            Vec across = AttitudeLaw.Cross(from, to);
            double sine = across.Length;
            double angle = Math.Atan2(sine, Vec.Dot(from, to));
            if (sine > Degenerate)
                return across * (angle / sine);
            if (angle < 1)
                return Vec.Zero;

            // Opposite directions: any axis across the two serves.
            Vec side = Math.Abs(from.X) < 0.9 ? new Vec(1, 0, 0) : new Vec(0, 0, 1);
            return (side - from * Vec.Dot(from, side)).Normalized() * angle;
        }
    }
}
