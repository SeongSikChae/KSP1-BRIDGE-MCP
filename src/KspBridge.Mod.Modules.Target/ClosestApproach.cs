using KspBridge.Mod.Modules.Flight;
using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Target
{
    /// <summary>Where something on an orbit is and how it moves, relative to the body the orbit goes around.</summary>
    public readonly struct OrbitState
    {
        public OrbitState(Vec position, Vec velocity)
        {
            Position = position;
            Velocity = velocity;
        }

        public Vec Position { get; }
        public Vec Velocity { get; }
    }

    /// <summary>One orbit as the closest approach search reads it.</summary>
    public sealed class OrbitTrack
    {
        private readonly Func<double, OrbitState> stateAt;

        /// <param name="stateAt">Position and velocity at a universal time, on the orbit without thrust.</param>
        /// <param name="apoapsisRadiusM">Positive infinity for an open orbit.</param>
        /// <param name="periodS">Null for an open orbit.</param>
        /// <param name="periapsisUt">A universal time at which the orbit is at its periapsis.</param>
        /// <param name="gravParameter">Of the body the orbit goes around.</param>
        public OrbitTrack(Func<double, OrbitState> stateAt, double periapsisRadiusM, double apoapsisRadiusM, double? periodS,
            double periapsisUt, double gravParameter)
        {
            this.stateAt = stateAt;
            PeriapsisRadiusM = periapsisRadiusM;
            ApoapsisRadiusM = apoapsisRadiusM;
            PeriodS = periodS;
            PeriapsisUt = periapsisUt;
            GravParameter = gravParameter;
        }

        public double PeriapsisRadiusM { get; }
        public double ApoapsisRadiusM { get; }
        public double? PeriodS { get; }
        public double PeriapsisUt { get; }
        public double GravParameter { get; }

        public OrbitState StateAt(double ut) => stateAt(ut);

        /// <summary>The smallest and largest distance from the body between two times, from the distances at those two.</summary>
        internal void RadiusRange(double fromUt, double toUt, double fromRadius, double toRadius, out double min, out double max)
        {
            min = Passes(PeriapsisUt, fromUt, toUt) ? PeriapsisRadiusM : Math.Min(fromRadius, toRadius);
            max = PeriodS is double period && Passes(PeriapsisUt + period / 2, fromUt, toUt)
                ? ApoapsisRadiusM
                : Math.Max(fromRadius, toRadius);
        }

        /// <summary>Whether a point passed at <paramref name="passUt"/>, and every period after and before it, falls between.</summary>
        private bool Passes(double passUt, double fromUt, double toUt)
        {
            double ut = PeriodS is double period ? passUt + Math.Ceiling((fromUt - passUt) / period) * period : passUt;
            return ut >= fromUt && ut <= toUt;
        }
    }

    /// <summary>When two orbits come closest, how far apart they are then and how fast they pass each other.</summary>
    public readonly struct Approach
    {
        public Approach(double ut, double distanceM, double relativeSpeedMps)
        {
            Ut = ut;
            DistanceM = distanceM;
            RelativeSpeedMps = relativeSpeedMps;
        }

        public double Ut { get; }
        public double DistanceM { get; }

        /// <summary>Length of the difference of the two velocities.</summary>
        public double RelativeSpeedMps { get; }
    }

    /// <summary>
    /// Finds the smallest distance between two orbits of one body over a time window, by cutting the window into pieces and
    /// dropping those that cannot hold anything nearer than what is already found. It keeps no state between calls.
    /// </summary>
    public static class ClosestApproach
    {
        private const int FirstPieces = 64;
        private const double MinHalfWidthS = 1e-4;

        /// <summary>
        /// The distance found is larger than the smallest one in the window by no more than the larger of
        /// <paramref name="toleranceM"/> and <paramref name="toleranceFraction"/> of it. Pieces are not cut below a half width of
        /// <see cref="MinHalfWidthS"/>, so with the defaults that holds while the two pass each other slower than 10 km/s.
        /// </summary>
        public static Approach Find(OrbitTrack first, OrbitTrack second, double fromUt, double toUt,
            double toleranceM = 1, double toleranceFraction = 0.001)
        {
            Approach best = new Approach(fromUt, double.PositiveInfinity, 0);

            Sample Look(double ut)
            {
                Sample sample = new Sample(ut, first.StateAt(ut), second.StateAt(ut));
                double distance = sample.Offset.Length;
                if (distance < best.DistanceM)
                    best = new Approach(ut, distance, sample.OffsetRate.Length);
                return sample;
            }

            Stack<Piece> pieces = new Stack<Piece>();
            double width = (toUt - fromUt) / FirstPieces;
            Sample start = Look(fromUt);
            for (int i = 1; i <= FirstPieces; i++)
            {
                Sample end = Look(i == FirstPieces ? toUt : fromUt + width * i);
                pieces.Push(new Piece(start, end));
                start = end;
            }

            while (pieces.Count > 0)
            {
                Piece piece = pieces.Pop();
                first.RadiusRange(piece.From.Ut, piece.To.Ut, piece.From.FirstRadius, piece.To.FirstRadius,
                    out double firstMin, out double firstMax);
                second.RadiusRange(piece.From.Ut, piece.To.Ut, piece.From.SecondRadius, piece.To.SecondRadius,
                    out double secondMin, out double secondMax);
                if (Math.Max(firstMin - secondMax, secondMin - firstMax) >= best.DistanceM)
                    continue;

                double half = (piece.To.Ut - piece.From.Ut) / 2;
                Sample middle = Look(piece.From.Ut + half);
                Vec offset = middle.Offset;
                Vec rate = middle.OffsetRate;

                // Where the two would be nearest if the offset went on in a straight line.
                double rateSquared = Vec.Dot(rate, rate);
                double step = rateSquared > 0 ? Math.Max(-half, Math.Min(half, -Vec.Dot(offset, rate) / rateSquared)) : 0;
                double linear = (offset + rate * step).Length;
                if (linear < best.DistanceM)
                    Look(Math.Max(piece.From.Ut, Math.Min(piece.To.Ut, middle.Ut + step)));

                // The most the two accelerations can differ inside the piece bounds how far the offset leaves that line.
                double accel = first.GravParameter / (firstMin * firstMin) + second.GravParameter / (secondMin * secondMin);
                double separation = offset.Length + rate.Length * half + accel * half * half / 2;
                double nearestToBody = Math.Min(firstMin, secondMin) - separation;
                if (nearestToBody > 0)
                    accel = Math.Min(accel,
                        2 * first.GravParameter * separation / (nearestToBody * nearestToBody * nearestToBody));
                double lowest = linear - accel * half * half / 2;

                double tolerance = Math.Max(toleranceM, toleranceFraction * best.DistanceM);
                // Written so that a piece whose bound is not a number is dropped, which keeps the search finite.
                if (!(lowest < best.DistanceM - tolerance / 2))
                    continue;
                if (half < MinHalfWidthS || middle.Ut == piece.From.Ut || middle.Ut == piece.To.Ut)
                    continue;
                pieces.Push(new Piece(middle, piece.To));
                pieces.Push(new Piece(piece.From, middle));
            }
            return best;
        }

        /// <summary>The second orbit seen from the first at one time.</summary>
        private readonly struct Sample
        {
            public Sample(double ut, OrbitState first, OrbitState second)
            {
                Ut = ut;
                Offset = second.Position - first.Position;
                OffsetRate = second.Velocity - first.Velocity;
                FirstRadius = first.Position.Length;
                SecondRadius = second.Position.Length;
            }

            public double Ut { get; }
            public Vec Offset { get; }
            public Vec OffsetRate { get; }
            public double FirstRadius { get; }
            public double SecondRadius { get; }
        }

        private readonly struct Piece
        {
            public Piece(Sample from, Sample to)
            {
                From = from;
                To = to;
            }

            public Sample From { get; }
            public Sample To { get; }
        }
    }
}
