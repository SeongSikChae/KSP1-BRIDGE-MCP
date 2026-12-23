using KspBridge.Mod.Modules.Flight;
using KspBridge.Mod.Modules.Target;
using System;

namespace KspBridge.Mod.Modules.Maneuver
{
    /// <summary>
    /// A two-body orbit, elliptic or hyperbolic, made from one state vector relative to the body, without the game. It does
    /// not change after it is made, so several threads may read it.
    /// </summary>
    internal sealed class KeplerOrbit
    {
        private const int Steps = 100;

        private readonly Vec position;
        private readonly Vec velocity;
        private readonly double ut;
        private readonly double radius;
        private readonly double rootMu;

        /// <summary>(position · velocity) / √μ.</summary>
        private readonly double sigma;

        /// <summary>The reciprocal of the semi-major axis; negative for a hyperbola.</summary>
        private readonly double alpha;

        /// <param name="position">Relative to the body.</param>
        /// <param name="ut">The universal time of the state.</param>
        /// <param name="gravParameter">Of the body.</param>
        public KeplerOrbit(Vec position, Vec velocity, double ut, double gravParameter)
        {
            this.position = position;
            this.velocity = velocity;
            this.ut = ut;
            GravParameter = gravParameter;
            radius = position.Length;
            rootMu = Math.Sqrt(gravParameter);
            double radial = Vec.Dot(position, velocity);
            sigma = radial / rootMu;
            alpha = 2 / radius - Vec.Dot(velocity, velocity) / gravParameter;

            Vec momentum = NodeFrame.Cross(position, velocity);
            Vec towardPeriapsis = NodeFrame.Cross(velocity, momentum) * (1 / gravParameter) - position * (1 / radius);
            Eccentricity = towardPeriapsis.Length;
            PeriapsisRadiusM = Vec.Dot(momentum, momentum) / gravParameter / (1 + Eccentricity);

            if (Eccentricity < 1 && alpha > 0)
            {
                double axis = 1 / alpha;
                double meanMotion = Math.Sqrt(gravParameter / (axis * axis * axis));
                double sine = radial / Math.Sqrt(gravParameter * axis);
                double anomaly = Math.Atan2(sine, 1 - radius * alpha);
                ApoapsisRadiusM = axis * (1 + Eccentricity);
                PeriodS = 2 * Math.PI / meanMotion;
                PeriapsisUt = ut - (anomaly - sine) / meanMotion;
            }
            else
            {
                double axis = -1 / alpha;
                double meanMotion = Math.Sqrt(gravParameter / (axis * axis * axis));
                double sine = radial / Math.Sqrt(gravParameter * axis);
                double x = sine / Eccentricity;
                double anomaly = Math.Sign(x) * Math.Log(Math.Abs(x) + Math.Sqrt(x * x + 1));
                ApoapsisRadiusM = double.PositiveInfinity;
                PeriodS = null;
                PeriapsisUt = ut - (sine - anomaly) / meanMotion;
            }
        }

        public double GravParameter { get; }
        public double Eccentricity { get; }
        public double PeriapsisRadiusM { get; }

        /// <summary>Positive infinity for an open orbit.</summary>
        public double ApoapsisRadiusM { get; }

        /// <summary>Null for an open orbit.</summary>
        public double? PeriodS { get; }

        /// <summary>A universal time at which the orbit is at its periapsis.</summary>
        public double PeriapsisUt { get; }

        /// <summary>This orbit as the closest approach search and the path judgement read it.</summary>
        public OrbitTrack Track()
            => new OrbitTrack(StateAt, PeriapsisRadiusM, ApoapsisRadiusM, PeriodS, PeriapsisUt, GravParameter);

        public OrbitState StateAt(double atUt)
        {
            double dt = atUt - ut;
            if (PeriodS is double period)
                dt = Math.IEEERemainder(dt, period);
            if (dt == 0)
                return new OrbitState(position, velocity);

            // Going back in time is going forward with the radial speed reversed.
            double chi = dt > 0 ? Anomaly(rootMu * dt, sigma) : -Anomaly(-rootMu * dt, -sigma);
            double z = alpha * chi * chi;
            double c = Stumpff.C(z);
            double s = Stumpff.S(z);
            double f = 1 - chi * chi * c / radius;
            double g = dt - chi * chi * chi * s / rootMu;
            Vec there = position * f + velocity * g;
            double distance = there.Length;
            double fRate = rootMu / (distance * radius) * chi * (z * s - 1);
            double gRate = 1 - chi * chi * c / distance;
            return new OrbitState(there, position * fRate + velocity * gRate);
        }

        /// <summary>
        /// The universal anomaly χ &gt; 0 that takes the time <paramref name="target"/> = √μ·Δt: Newton kept inside a bracket,
        /// on a function that only rises (its slope is the distance from the body).
        /// </summary>
        private double Anomaly(double target, double radialTerm)
        {
            double low = 0;
            double high = alpha > 0 ? Math.Max(target * alpha, 1) : Math.Max(Math.Min(target / radius, Math.Sqrt(1 / -alpha)), 1);
            double chi = high;
            for (int i = 0; i < Steps; i++)
            {
                double z = alpha * chi * chi;
                double c = Stumpff.C(z);
                double s = Stumpff.S(z);
                double miss = radialTerm * chi * chi * c + (1 - alpha * radius) * chi * chi * chi * s + radius * chi - target;
                // A value that overflowed is past the target.
                if (miss < 0)
                {
                    low = chi;
                    if (chi >= high)
                    {
                        high *= 2;
                        chi = high;
                        continue;
                    }
                }
                else
                {
                    high = chi;
                }
                double slope = chi * chi * c + radialTerm * chi * (1 - z * s) + radius * (1 - z * c);
                double next = chi - miss / slope;
                if (Math.Abs(next - chi) <= 1e-14 * chi)
                    return next;
                if (!(next > low && next < high))
                    next = (low + high) / 2;
                if (next == chi)
                    break;
                chi = next;
            }
            return chi;
        }
    }
}
