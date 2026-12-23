using KspBridge.Mod.Modules.Flight;
using System;

namespace KspBridge.Mod.Modules.Target.Tests
{
    /// <summary>A two-body orbit, elliptic or hyperbolic, made from its elements.</summary>
    internal sealed class TestOrbit
    {
        /// <summary>Kerbin.</summary>
        public const double Mu = 3.5316e12;

        private readonly double periapsisRadius;
        private readonly double eccentricity;
        private readonly double periapsisUt;
        private readonly double semiAxis;
        private readonly double meanMotion;
        private readonly Vec towardPeriapsis;
        private readonly Vec alongPeriapsis;

        public TestOrbit(double periapsisRadius, double eccentricity, double inclinationDeg = 0, double nodeDeg = 0,
            double argumentDeg = 0, double periapsisUt = 0)
        {
            this.periapsisRadius = periapsisRadius;
            this.eccentricity = eccentricity;
            this.periapsisUt = periapsisUt;
            semiAxis = periapsisRadius / Math.Abs(1 - eccentricity);
            meanMotion = Math.Sqrt(Mu / (semiAxis * semiAxis * semiAxis));

            double i = inclinationDeg * Math.PI / 180;
            double o = nodeDeg * Math.PI / 180;
            double w = argumentDeg * Math.PI / 180;
            towardPeriapsis = new Vec(
                Math.Cos(o) * Math.Cos(w) - Math.Sin(o) * Math.Sin(w) * Math.Cos(i),
                Math.Sin(o) * Math.Cos(w) + Math.Cos(o) * Math.Sin(w) * Math.Cos(i),
                Math.Sin(w) * Math.Sin(i));
            alongPeriapsis = new Vec(
                -Math.Cos(o) * Math.Sin(w) - Math.Sin(o) * Math.Cos(w) * Math.Cos(i),
                -Math.Sin(o) * Math.Sin(w) + Math.Cos(o) * Math.Cos(w) * Math.Cos(i),
                Math.Cos(w) * Math.Sin(i));
        }

        public bool IsOpen => eccentricity >= 1;

        public double? PeriodS => IsOpen ? (double?)null : 2 * Math.PI / meanMotion;

        public OrbitTrack Track
            => new OrbitTrack(StateAt, periapsisRadius,
                IsOpen ? double.PositiveInfinity : semiAxis * (1 + eccentricity), PeriodS, periapsisUt, Mu);

        public OrbitFacts Around(string body) => new OrbitFacts(body, Track);

        public OrbitState StateAt(double ut) => IsOpen ? Hyperbolic(ut) : Elliptic(ut);

        /// <summary>Kepler's equation written so that it keeps its precision for eccentricities next to 1.</summary>
        private OrbitState Elliptic(double ut)
        {
            double period = 2 * Math.PI / meanMotion;
            double anomaly = meanMotion * Math.IEEERemainder(ut - periapsisUt, period);
            double e = eccentricity;
            double solved = Solve(Math.Abs(anomaly), Math.PI,
                x => (1 - e) * x + e * MinusSine(x),
                x => (1 - e) + 2 * e * Square(Math.Sin(x / 2)));
            double angle = anomaly < 0 ? -solved : solved;

            double half = Square(Math.Sin(angle / 2));
            double minor = semiAxis * Math.Sqrt((1 - e) * (1 + e));
            double rate = meanMotion / ((1 - e) + 2 * e * half);
            return State(periapsisRadius - 2 * semiAxis * half, minor * Math.Sin(angle),
                -semiAxis * Math.Sin(angle) * rate, minor * Math.Cos(angle) * rate);
        }

        private OrbitState Hyperbolic(double ut)
        {
            double anomaly = meanMotion * (ut - periapsisUt);
            double e = eccentricity;
            double size = Math.Abs(anomaly);
            double upper = 1;
            while ((e - 1) * Math.Sinh(upper) - MinusSinh(upper) < size)
                upper *= 2;
            double solved = Solve(size, upper,
                x => (e - 1) * Math.Sinh(x) - MinusSinh(x),
                x => (e - 1) + 2 * e * Square(Math.Sinh(x / 2)));
            double angle = anomaly < 0 ? -solved : solved;

            double half = Square(Math.Sinh(angle / 2));
            double minor = semiAxis * Math.Sqrt((e - 1) * (e + 1));
            double rate = meanMotion / ((e - 1) + 2 * e * half);
            return State(periapsisRadius - 2 * semiAxis * half, minor * Math.Sinh(angle),
                -semiAxis * Math.Sinh(angle) * rate, minor * Math.Cosh(angle) * rate);
        }

        private OrbitState State(double x, double y, double vx, double vy)
            => new OrbitState(x * towardPeriapsis + y * alongPeriapsis, vx * towardPeriapsis + vy * alongPeriapsis);

        private static double Square(double x) => x * x;

        /// <summary>x − sin x.</summary>
        private static double MinusSine(double x)
        {
            if (Math.Abs(x) > 0.1)
                return x - Math.Sin(x);
            double s = x * x;
            return x * s / 6 * (1 - s / 20 * (1 - s / 42));
        }

        /// <summary>x − sinh x.</summary>
        private static double MinusSinh(double x)
        {
            if (Math.Abs(x) > 0.1)
                return x - Math.Sinh(x);
            double s = x * x;
            return -x * s / 6 * (1 + s / 20 * (1 + s / 42));
        }

        /// <summary>The x in [0, upper] where the increasing function reaches the value: Newton kept inside a bracket.</summary>
        private static double Solve(double value, double upper, Func<double, double> function, Func<double, double> slope)
        {
            double low = 0, high = upper, x = upper / 2;
            for (int i = 0; i < 200; i++)
            {
                double miss = function(x) - value;
                if (miss > 0)
                    high = x;
                else
                    low = x;
                double step = miss / slope(x);
                if (Math.Abs(step) <= 1e-15 * x)
                    break;
                double next = x - step;
                if (!(next > low && next < high))
                    next = (low + high) / 2;
                if (next == x)
                    break;
                x = next;
            }
            return x;
        }
    }
}
