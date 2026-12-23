using KspBridge.Mod.Modules.Flight;
using KspBridge.Mod.Modules.Target;
using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Maneuver.Tests
{
    /// <summary>
    /// A two-body orbit around Kerbin worked out from its elements, apart from the code under test, and the distances and
    /// altitudes read from it by sampling.
    /// </summary>
    internal sealed class TestConic
    {
        public const double Mu = 3.5316e12;
        public const double Radius = 600000;
        public const double AtmosphereM = 70000;

        private readonly double periapsisRadius;
        private readonly double eccentricity;
        private readonly double periapsisUt;
        private readonly double semiAxis;
        private readonly double meanMotion;
        private readonly Vec toward;
        private readonly Vec along;

        private TestConic(Vec toward, Vec along, double periapsisRadius, double eccentricity, double periapsisUt)
        {
            this.toward = toward;
            this.along = along;
            this.periapsisRadius = periapsisRadius;
            this.eccentricity = eccentricity;
            this.periapsisUt = periapsisUt;
            semiAxis = periapsisRadius / Math.Abs(1 - eccentricity);
            meanMotion = Math.Sqrt(Mu / (semiAxis * semiAxis * semiAxis));
        }

        /// <param name="argumentDeg">Where the periapsis is, counted from the x axis in the direction of motion.</param>
        /// <param name="inclinationDeg">About the x axis.</param>
        public static TestConic Of(double periapsisRadius, double eccentricity, double argumentDeg = 0, double periapsisUt = 0,
            double inclinationDeg = 0)
        {
            double w = argumentDeg * Math.PI / 180;
            double i = inclinationDeg * Math.PI / 180;
            return new TestConic(
                new Vec(Math.Cos(w), Math.Sin(w) * Math.Cos(i), Math.Sin(w) * Math.Sin(i)),
                new Vec(-Math.Sin(w), Math.Cos(w) * Math.Cos(i), Math.Cos(w) * Math.Sin(i)),
                periapsisRadius, eccentricity, periapsisUt);
        }

        /// <summary>A circular orbit on which the craft is at this angle from the x axis at the time.</summary>
        public static TestConic Circle(double altitudeM, double angleRad = 0, double ut = 0, double inclinationDeg = 0)
        {
            double r = Radius + altitudeM;
            double meanMotion = Math.Sqrt(Mu / (r * r * r));
            return Of(r, 0, 0, ut - angleRad / meanMotion, inclinationDeg);
        }

        public static TestConic Through(OrbitState state, double ut)
        {
            Vec r = state.Position;
            Vec v = state.Velocity;
            Vec h = NodeFrame.Cross(r, v);
            Vec e = NodeFrame.Cross(v, h) * (1 / Mu) - r.Normalized();
            double eccentricity = e.Length;
            Vec toward = eccentricity > 1e-9 ? e.Normalized() : r.Normalized();
            Vec along = NodeFrame.Cross(h.Normalized(), toward);
            double periapsisRadius = Vec.Dot(h, h) / Mu / (1 + eccentricity);
            double nu = Math.Atan2(Vec.Dot(r, along), Vec.Dot(r, toward));
            double mean;
            double axis = periapsisRadius / Math.Abs(1 - eccentricity);
            if (eccentricity < 1)
            {
                double big = 2 * Math.Atan(Math.Sqrt((1 - eccentricity) / (1 + eccentricity)) * Math.Tan(nu / 2));
                mean = big - eccentricity * Math.Sin(big);
            }
            else
            {
                double t = Math.Sqrt((eccentricity - 1) / (eccentricity + 1)) * Math.Tan(nu / 2);
                double big = Math.Log((1 + t) / (1 - t));
                mean = eccentricity * Math.Sinh(big) - big;
            }
            return new TestConic(toward, along, periapsisRadius, eccentricity, ut - mean / Math.Sqrt(Mu / (axis * axis * axis)));
        }

        public double Eccentricity => eccentricity;
        public double PeriapsisRadiusM => periapsisRadius;
        public double ApoapsisRadiusM => eccentricity < 1 ? semiAxis * (1 + eccentricity) : double.PositiveInfinity;
        public double? PeriodS => eccentricity < 1 ? 2 * Math.PI / meanMotion : (double?)null;
        public double PeriapsisUt => periapsisUt;

        public OrbitState StateAt(double ut)
        {
            double e = eccentricity;
            double mean = meanMotion * (ut - periapsisUt);
            if (e < 1)
            {
                mean = Math.IEEERemainder(mean, 2 * Math.PI);
                double big = e < 0.8 ? mean : Math.PI * Math.Sign(mean);
                for (int i = 0; i < 60; i++)
                {
                    double step = (big - e * Math.Sin(big) - mean) / (1 - e * Math.Cos(big));
                    big -= step;
                    if (Math.Abs(step) < 1e-13)
                        break;
                }
                double minor = semiAxis * Math.Sqrt(1 - e * e);
                double rate = meanMotion / (1 - e * Math.Cos(big));
                return State(semiAxis * (Math.Cos(big) - e), minor * Math.Sin(big),
                    -semiAxis * Math.Sin(big) * rate, minor * Math.Cos(big) * rate);
            }
            else
            {
                double big = Math.Sign(mean) * Math.Log(2 * Math.Abs(mean) / e + 1.8);
                for (int i = 0; i < 60; i++)
                {
                    double step = (e * Math.Sinh(big) - big - mean) / (e * Math.Cosh(big) - 1);
                    big -= step;
                    if (Math.Abs(step) < 1e-13)
                        break;
                }
                double minor = semiAxis * Math.Sqrt(e * e - 1);
                double rate = meanMotion / (e * Math.Cosh(big) - 1);
                return State(semiAxis * (e - Math.Cosh(big)), minor * Math.Sinh(big),
                    -semiAxis * Math.Sinh(big) * rate, minor * Math.Cosh(big) * rate);
            }
        }

        private double MaxSpeedMps => Math.Sqrt(Mu * (1 + eccentricity) / periapsisRadius);

        /// <summary>The smallest distance to the other orbit between two times, and when it is.</summary>
        public double Closest(TestConic other, double fromUt, double toUt, out double when)
        {
            double Distance(double ut) => (StateAt(ut).Position - other.StateAt(ut).Position).Length;

            // Samples 8 s apart, farther where the two cannot come nearer than the best sample yet in that time.
            double speed = MaxSpeedMps + other.MaxSpeedMps;
            List<double> times = new List<double>();
            List<double> samples = new List<double>();
            double nearest = double.PositiveInfinity;
            for (double ut = fromUt; ut < toUt; ut += Math.Max(8, (samples[samples.Count - 1] - nearest) / speed))
            {
                times.Add(ut);
                samples.Add(Distance(ut));
                nearest = Math.Min(nearest, samples[samples.Count - 1]);
            }
            times.Add(toUt);
            samples.Add(Distance(toUt));

            int count = samples.Count - 1;
            double best = double.PositiveInfinity;
            when = fromUt;
            for (int i = 0; i <= count; i++)
            {
                if ((i > 0 && samples[i] > samples[i - 1]) || (i < count && samples[i] > samples[i + 1]))
                    continue;
                double low = times[Math.Max(0, i - 1)];
                double high = times[Math.Min(count, i + 1)];
                for (int k = 0; k < 60; k++)
                {
                    double third = (high - low) / 3;
                    if (Distance(low + third) < Distance(high - third))
                        high -= third;
                    else
                        low += third;
                }
                double refined = Distance(low);
                if (Math.Min(refined, samples[i]) < best)
                {
                    best = Math.Min(refined, samples[i]);
                    when = refined <= samples[i] ? low : times[i];
                }
            }
            return best;
        }

        /// <summary>
        /// The lowest altitude between two times, from samples a second apart and both ends. An orbit whose periapsis is
        /// above <paramref name="enoughM"/> is not sampled; its periapsis altitude is given.
        /// </summary>
        public double LowestAltitude(double fromUt, double toUt, double enoughM = double.PositiveInfinity)
        {
            if (periapsisRadius - Radius >= enoughM)
                return periapsisRadius - Radius;
            double lowest = Math.Min(StateAt(fromUt).Position.Length, StateAt(toUt).Position.Length);
            double speed = MaxSpeedMps;
            double step = 1;
            for (double ut = fromUt; ut < toUt; ut += step)
            {
                double radius = StateAt(ut).Position.Length;
                lowest = Math.Min(lowest, radius);
                step = Math.Max(1, (radius - lowest) / speed);
            }
            return lowest - Radius;
        }

        private OrbitState State(double x, double y, double vx, double vy)
            => new OrbitState(x * toward + y * along, vx * toward + vy * along);
    }
}
