using KspBridge.Mod.Modules.Flight;
using KspBridge.Mod.Modules.Target;
using System;

namespace KspBridge.Mod.Modules.Maneuver
{
    /// <summary>
    /// The plane and shape of an orbit and when it passes a direction from the body, without the game. It does not change
    /// after it is made, so several threads may read it.
    /// </summary>
    internal sealed class ConicShape
    {
        /// <summary>Below this eccentricity the periapsis direction is noise, so angles are counted from the given state.</summary>
        private const double CircularBelow = 1e-9;

        private readonly Vec toward;
        private readonly Vec along;
        private readonly double eccentricity;
        private readonly double semiLatus;
        private readonly double meanMotion;
        private readonly double meanAtState;
        private readonly double stateUt;
        private readonly double? periodS;

        /// <param name="state">Relative to the body.</param>
        /// <param name="ut">The universal time of the state.</param>
        public ConicShape(OrbitState state, double ut, double gravParameter)
        {
            Vec position = state.Position;
            Vec momentum = NodeFrame.Cross(position, state.Velocity);
            Vec towardPeriapsis = NodeFrame.Cross(state.Velocity, momentum) * (1 / gravParameter) - position * (1 / position.Length);
            eccentricity = towardPeriapsis.Length;
            Normal = momentum.Normalized();
            toward = eccentricity > CircularBelow ? towardPeriapsis.Normalized() : position.Normalized();
            along = NodeFrame.Cross(Normal, toward);
            semiLatus = Vec.Dot(momentum, momentum) / gravParameter;
            double axis = semiLatus / Math.Abs(1 - eccentricity * eccentricity);
            meanMotion = Math.Sqrt(gravParameter / (axis * axis * axis));
            meanAtState = MeanAnomaly(AngleOf(position), eccentricity);
            stateUt = ut;
            periodS = eccentricity < 1 ? 2 * Math.PI / meanMotion : (double?)null;
        }

        public Vec Normal { get; }

        /// <summary>The mean anomaly at a true anomaly; the hyperbolic one for an eccentricity above 1.</summary>
        public static double MeanAnomaly(double trueAnomaly, double eccentricity)
        {
            if (eccentricity < 1)
            {
                double eccentric = 2 * Math.Atan2(Math.Sqrt(1 - eccentricity) * Math.Sin(trueAnomaly / 2),
                    Math.Sqrt(1 + eccentricity) * Math.Cos(trueAnomaly / 2));
                return eccentric - eccentricity * Math.Sin(eccentric);
            }
            double half = Math.Sqrt((eccentricity - 1) / (eccentricity + 1)) * Math.Tan(trueAnomaly / 2);
            double hyperbolic = Math.Log((1 + half) / (1 - half));
            return eccentricity * Math.Sinh(hyperbolic) - hyperbolic;
        }

        /// <summary>The direction in this plane nearest to the given one.</summary>
        public Vec IntoPlane(Vec direction) => (direction - Normal * Vec.Dot(direction, Normal)).Normalized();

        /// <summary>False where an open orbit never goes.</summary>
        /// <param name="inPlane">A unit vector in the plane.</param>
        public bool TryRadius(Vec inPlane, out double radius)
        {
            double denominator = 1 + eccentricity * Vec.Dot(inPlane, toward);
            radius = semiLatus / denominator;
            return denominator > 0;
        }

        /// <summary>The first time from <paramref name="fromUt"/> on in this direction; false for an open orbit already past it.</summary>
        /// <param name="inPlane">A unit vector in the plane, one <see cref="TryRadius"/> accepts.</param>
        public bool TryTimeAt(Vec inPlane, double fromUt, out double ut)
        {
            ut = stateUt + (MeanAnomaly(AngleOf(inPlane), eccentricity) - meanAtState) / meanMotion;
            if (periodS is double period)
                ut += Math.Ceiling((fromUt - ut) / period) * period;
            return ut >= fromUt;
        }

        private double AngleOf(Vec direction) => Math.Atan2(Vec.Dot(direction, along), Vec.Dot(direction, toward));
    }
}
