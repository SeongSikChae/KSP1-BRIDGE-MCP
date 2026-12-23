using KspBridge.Mod.Modules.Flight;
using KspBridge.Mod.Modules.Target;
using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;

namespace KspBridge.Mod.Modules.Maneuver
{
    /// <summary>A prograde-only node whose closest approach is within the transfer threshold.</summary>
    internal sealed class InterceptSolution
    {
        public InterceptSolution(double ut, double progradeMps, double distanceM)
        {
            Ut = ut;
            ProgradeMps = progradeMps;
            DistanceM = distanceM;
        }

        /// <summary>Of the node.</summary>
        public double Ut { get; }

        public double ProgradeMps { get; }

        /// <summary>The closest approach after the node is no farther than this.</summary>
        public double DistanceM { get; }
    }

    /// <summary>What a search for a transfer looked at and found.</summary>
    internal sealed class InterceptResult
    {
        public InterceptResult(IReadOnlyList<double> triedUts, IReadOnlyList<InterceptSolution> found)
        {
            TriedUts = triedUts;
            Found = found;
            Best = found.OrderBy(s => Math.Abs(s.ProgradeMps)).FirstOrDefault();
        }

        /// <summary>The node times looked at.</summary>
        public IReadOnlyList<double> TriedUts { get; }

        /// <summary>Every node tried that meets the threshold and keeps to the path condition.</summary>
        public IReadOnlyList<InterceptSolution> Found { get; }

        /// <summary>The found one with the smallest delta-v; null when none was found.</summary>
        public InterceptSolution Best { get; }
    }

    /// <summary>
    /// A node time and a prograde delta-v that take the active vessel near the target, without the game. At each time of a
    /// scan over the window it tries the current orbit and solves for the speeds that meet the target within one turn, then
    /// narrows in around the cheapest ones.
    /// </summary>
    internal static class InterceptSearch
    {
        /// <summary>The farthest the closest approach after the node may be (m).</summary>
        public const double ThresholdM = 10000;

        /// <summary>What a solved node aims for, a little inside, as the game works the orbits out slightly differently.</summary>
        private const double AimM = 9850;

        /// <summary>A distance at the meeting time this small needs no closest approach search.</summary>
        private const double SureM = 9950;

        private const int FewestCells = 360;
        private const int MostCells = 1440;
        private const int CellsPerPeriod = 180;
        private const int AngleSamples = 48;
        private const int AngleHalvings = 30;
        private const double AngleCloseM = 50;
        private const int NarrowedMinima = 6;
        private const double FinestStepS = 2;
        private const double SpeedStepMps = 0.01;

        /// <summary>The target itself and the four sides of it.</summary>
        private static readonly Aside[] Asides =
        {
            new Aside(0, 0), new Aside(-1, 0), new Aside(1, 0), new Aside(0, -1), new Aside(0, 1),
        };

        /// <summary>The angle between the two orbit planes (°), 180 for a target going round the other way.</summary>
        public static double RelativeInclinationDeg(RendezvousStates states)
        {
            Vec own = NodeFrame.Cross(states.Active.Position, states.Active.Velocity);
            Vec other = NodeFrame.Cross(states.Target.Position, states.Target.Velocity);
            return Math.Atan2(NodeFrame.Cross(own, other).Length, Vec.Dot(own, other)) * 180 / Math.PI;
        }

        /// <param name="states">Both on their orbits at <paramref name="statesUt"/>; the active orbit is a closed one.</param>
        public static InterceptResult Solve(RendezvousStates states, double statesUt, SearchWindow window)
        {
            Search search = new Search(states, statesUt);
            double length = window.ToUt - window.FromUt;
            int cells = (int)Math.Max(FewestCells, Math.Min(MostCells, Math.Ceiling(CellsPerPeriod * length / search.PeriodS)));
            double[] times = Enumerable.Range(0, cells + 1)
                .Select(i => i == cells ? window.ToUt : window.FromUt + length * i / cells)
                .ToArray();
            List<InterceptSolution>[] atTime = new List<InterceptSolution>[times.Length];
            Parallel.For(0, times.Length, i => atTime[i] = search.At(times[i]));

            List<double> tried = new List<double>(times);
            List<InterceptSolution> found = atTime.SelectMany(s => s).ToList();
            // Nothing is cheaper than not burning at all.
            if (found.Any(s => s.ProgradeMps == 0))
                return new InterceptResult(tried, found);

            InterceptSolution[] cheapest = atTime.Select(Cheapest).ToArray();
            double[] costs = cheapest.Select(Cost).ToArray();
            int[] minima = Enumerable.Range(0, costs.Length)
                .Where(i => cheapest[i] != null && (i == 0 || costs[i] <= costs[i - 1])
                    && (i == costs.Length - 1 || costs[i] <= costs[i + 1]))
                .OrderBy(i => costs[i])
                .Take(NarrowedMinima)
                .ToArray();
            InterceptResult[] narrowed = new InterceptResult[minima.Length];
            Parallel.For(0, minima.Length, k => narrowed[k] = Narrow(search, cheapest[minima[k]], length / cells, window));
            foreach (InterceptResult around in narrowed)
            {
                tried.AddRange(around.TriedUts);
                found.AddRange(around.Found);
            }
            return new InterceptResult(tried, found);
        }

        /// <summary>Steps to either side of the node time, halving the step, towards the smaller delta-v.</summary>
        private static InterceptResult Narrow(Search search, InterceptSolution start, double step, SearchWindow window)
        {
            List<double> tried = new List<double>();
            List<InterceptSolution> found = new List<InterceptSolution>();
            InterceptSolution best = search.Lower(start, found);
            do
            {
                step /= 2;
                double centre = best.Ut;
                foreach (double side in new[] { centre - step, centre + step })
                {
                    if (side < window.FromUt || side > window.ToUt)
                        continue;
                    List<InterceptSolution> there = search.At(side);
                    tried.Add(side);
                    found.AddRange(there);
                    InterceptSolution candidate = Cheapest(there);
                    if (candidate == null)
                    {
                        candidate = search.Try(side, best.ProgradeMps, ThresholdM);
                        if (candidate == null)
                            continue;
                        found.Add(candidate);
                    }
                    candidate = search.Lower(candidate, found);
                    if (Cost(candidate) < Cost(best))
                        best = candidate;
                }
            }
            while (step > FinestStepS);
            return new InterceptResult(tried, found);
        }

        private static InterceptSolution Cheapest(List<InterceptSolution> solutions)
            => solutions.OrderBy(Cost).FirstOrDefault();

        private static double Cost(InterceptSolution solution)
            => solution == null ? double.PositiveInfinity : Math.Abs(solution.ProgradeMps);

        /// <summary>The active vessel where a node would be.</summary>
        private readonly struct Burn
        {
            public Burn(OrbitState state)
            {
                Position = state.Position;
                Velocity = state.Velocity;
                Radius = Position.Length;
                Speed = Velocity.Length;
                Out = Position.Normalized();
                Along = NodeFrame.Cross(NodeFrame.Cross(Position, Velocity), Position).Normalized();
                double forward = Vec.Dot(Velocity, Along);
                CosClimb = forward / Speed;
                TanClimb = Vec.Dot(Velocity, Out) / forward;
            }

            public Vec Position { get; }
            public Vec Velocity { get; }
            public double Radius { get; }
            public double Speed { get; }

            /// <summary>Unit vectors of the orbit plane: away from the body, and square to that in the direction of motion.</summary>
            public Vec Out { get; }

            public Vec Along { get; }

            /// <summary>Of the angle of the velocity above the local horizontal.</summary>
            public double CosClimb { get; }

            public double TanClimb { get; }
        }

        /// <summary>
        /// Where a transfer aims beside the target, each −1, 0 or 1: away from the body, and ahead in the direction of motion.
        /// </summary>
        private readonly struct Aside
        {
            public Aside(int outward, int along)
            {
                Out = outward;
                Along = along;
            }

            public int Out { get; }
            public int Along { get; }
        }

        /// <summary>A transfer that reaches the target's distance after turning by an angle, and how far off in angle the target is.</summary>
        private readonly struct Meeting
        {
            public Meeting(double angle, double speed, double ut, double mismatch, double radius, double offPlane)
            {
                Angle = angle;
                Speed = speed;
                Ut = ut;
                Mismatch = mismatch;
                Radius = radius;
                OffPlane = offPlane;
            }

            public double Angle { get; }

            /// <summary>After the burn.</summary>
            public double Speed { get; }

            /// <summary>When the transfer is at the angle.</summary>
            public double Ut { get; }

            public double Mismatch { get; }
            public double Radius { get; }

            /// <summary>How far the point met at lies off the target's plane.</summary>
            public double OffPlane { get; }
        }

        /// <summary>One pair of orbits. It does not change, so the scan reads it from several threads.</summary>
        private sealed class Search
        {
            private readonly KeplerOrbit active;
            private readonly KeplerOrbit target;
            private readonly OrbitTrack targetTrack;
            private readonly ConicShape targetShape;
            private readonly double mu;
            private readonly double floorRadius;

            public Search(RendezvousStates states, double statesUt)
            {
                mu = states.GravParameter;
                floorRadius = states.BodyRadiusM + states.PathFloorM;
                active = new KeplerOrbit(states.Active.Position, states.Active.Velocity, statesUt, mu);
                target = new KeplerOrbit(states.Target.Position, states.Target.Velocity, statesUt, mu);
                targetTrack = target.Track();
                targetShape = new ConicShape(states.Target, statesUt, mu);
            }

            /// <summary>Of the active orbit.</summary>
            public double PeriodS => active.PeriodS.Value;

            /// <summary>The nodes worked out for this node time that meet both conditions.</summary>
            public List<InterceptSolution> At(double ut)
            {
                List<InterceptSolution> found = new List<InterceptSolution>();
                Burn burn = new Burn(active.StateAt(ut));
                // A node below the floor starts below it.
                if (!(burn.Radius >= floorRadius))
                    return found;
                Keep(found, Try(ut, burn, 0, ThresholdM));
                MeetAlongTheWay(ut, burn, found);
                MeetAfterOneTurn(ut, burn, found);
                return found;
            }

            /// <summary>The node with this delta-v when it meets the limit and the path condition; null otherwise.</summary>
            public InterceptSolution Try(double ut, double progradeMps, double limitM)
            {
                Burn burn = new Burn(active.StateAt(ut));
                return burn.Radius >= floorRadius ? Try(ut, burn, progradeMps, limitM) : null;
            }

            /// <summary>The smallest delta-v found by halving between none and that of a solution at the same node time.</summary>
            public InterceptSolution Lower(InterceptSolution solution, List<InterceptSolution> found)
            {
                Burn burn = new Burn(active.StateAt(solution.Ut));
                double low = 0;
                double high = solution.ProgradeMps;
                InterceptSolution best = solution;
                while (Math.Abs(high - low) > SpeedStepMps)
                {
                    double middle = (low + high) / 2;
                    InterceptSolution there = Try(solution.Ut, burn, middle, AimM);
                    if (there == null)
                    {
                        low = middle;
                        continue;
                    }
                    high = middle;
                    best = there;
                    found.Add(there);
                }
                return best;
            }

            private static void Keep(List<InterceptSolution> found, InterceptSolution solution)
            {
                if (solution != null)
                    found.Add(solution);
            }

            /// <param name="meetUt">When the node was worked out to be near the target.</param>
            private InterceptSolution Try(double ut, Burn burn, double progradeMps, double limitM, double? meetUt = null)
            {
                double speed = burn.Speed + progradeMps;
                if (!(speed > 0))
                    return null;
                KeplerOrbit after = new KeplerOrbit(burn.Position, burn.Velocity * (speed / burn.Speed), ut, mu);
                if (!(after.PeriodS is double period))
                    return null;
                // Above the floor all the way round, being near at any time within the turn settles both conditions.
                if (meetUt is double meet && after.PeriapsisRadiusM >= floorRadius)
                {
                    double apart = (after.StateAt(meet).Position - target.StateAt(meet).Position).Length;
                    if (apart <= Math.Min(SureM, limitM))
                        return new InterceptSolution(ut, progradeMps, apart);
                }
                OrbitTrack track = after.Track();
                Approach approach = ClosestApproach.Find(track, targetTrack, ut, ut + period);
                return approach.DistanceM <= limitM && RendezvousPath.Holds(track, ut, approach.Ut, floorRadius)
                    ? new InterceptSolution(ut, progradeMps, approach.DistanceM)
                    : null;
            }

            /// <summary>The target's distance from the body in a direction, and how far off its plane that point lies.</summary>
            private bool TryTarget(Vec direction, out double radius, out double offPlane)
            {
                bool reached = targetShape.TryRadius(targetShape.IntoPlane(direction), out radius);
                offPlane = radius * Vec.Dot(direction, targetShape.Normal);
                return reached;
            }

            /// <summary>
            /// The transfer that turns by <paramref name="angle"/> to beside the target: as far from it as the planes leave of
            /// the aimed distance, in the direction <paramref name="aside"/> says.
            /// </summary>
            private bool TryMeet(double ut, Burn burn, double angle, Aside aside, out Meeting meeting)
            {
                meeting = default;
                double cos = Math.Cos(angle);
                double sin = Math.Sin(angle);
                if (!TryTarget(burn.Out * cos + burn.Along * sin, out double radius, out double offPlane))
                    return false;
                // Where the planes alone are farther apart than aimed, the meeting stays defined and aims at the target itself,
                // so a root next to there is not lost between two samples.
                double room = Room(offPlane);
                // Beside the target along its motion, the transfer aims at the target's distance where the target then is.
                double lead = aside.Along * room / radius;
                if (lead != 0 && !TryTarget(burn.Out * Math.Cos(angle + lead) + burn.Along * Math.Sin(angle + lead),
                        out radius, out offPlane))
                    return false;
                double aimed = radius + aside.Out * room;

                // The conic through both points with the burn's direction of motion.
                double inverseLatus = (1 / aimed - (cos - sin * burn.TanClimb) / burn.Radius) / (1 - cos);
                if (!(inverseLatus > 0))
                    return false;
                double latus = 1 / inverseLatus;
                double eccentricityCos = latus / burn.Radius - 1;
                double eccentricitySin = latus / burn.Radius * burn.TanClimb;
                double eccentricity = Math.Sqrt(eccentricityCos * eccentricityCos + eccentricitySin * eccentricitySin);
                if (!(eccentricity < 1))
                    return false;
                double speed = Math.Sqrt(mu * latus) / (burn.Radius * burn.CosClimb);
                double axis = latus / (1 - eccentricity * eccentricity);
                double start = Math.Atan2(eccentricitySin, eccentricityCos);
                double mean = ConicShape.MeanAnomaly(start + angle, eccentricity) - ConicShape.MeanAnomaly(start, eccentricity);
                mean -= Math.Floor(mean / (2 * Math.PI)) * 2 * Math.PI;
                double meetUt = ut + mean / Math.Sqrt(mu / (axis * axis * axis));

                Vec there = target.StateAt(meetUt).Position;
                double mismatch = Math.IEEERemainder(
                    Math.Atan2(Vec.Dot(there, burn.Along), Vec.Dot(there, burn.Out)) - angle - lead, 2 * Math.PI);
                meeting = new Meeting(angle, speed, meetUt, mismatch, aimed, offPlane);
                return true;
            }

            /// <summary>How far in the plane one may still miss by and stay within the aimed distance.</summary>
            private static double Room(double otherMiss) => Math.Sqrt(Math.Max(0, AimM * AimM - otherMiss * otherMiss));

            /// <summary>Meetings where the transfer passes the target's distance, away from the burn point.</summary>
            private void MeetAlongTheWay(double ut, Burn burn, List<InterceptSolution> found)
            {
                foreach (Aside aside in Asides)
                {
                    bool isPreviousValid = false;
                    Meeting previous = default;
                    for (int i = 0; i < AngleSamples; i++)
                    {
                        bool isValid = TryMeet(ut, burn, 2 * Math.PI * (i + 0.5) / AngleSamples, aside, out Meeting meeting);
                        // A jump by about a whole turn is the angle wrapping round, not the target being met.
                        if (isValid && isPreviousValid && meeting.Mismatch < 0 != previous.Mismatch < 0
                            && Math.Abs(meeting.Mismatch - previous.Mismatch) < Math.PI)
                        {
                            Meeting met = Between(ut, burn, aside, previous, meeting);
                            if (Math.Abs(met.OffPlane) <= ThresholdM)
                                Keep(found, Try(ut, burn, met.Speed - burn.Speed, ThresholdM, met.Ut));
                        }
                        isPreviousValid = isValid;
                        previous = meeting;
                    }
                }
            }

            private Meeting Between(double ut, Burn burn, Aside aside, Meeting low, Meeting high)
            {
                for (int i = 0; i < AngleHalvings; i++)
                {
                    if (!TryMeet(ut, burn, (low.Angle + high.Angle) / 2, aside, out Meeting middle))
                        break;
                    if (Math.Abs(middle.Mismatch) * middle.Radius < AngleCloseM)
                        return middle;
                    if (middle.Mismatch < 0 == low.Mismatch < 0)
                        low = middle;
                    else
                        high = middle;
                }
                return low;
            }

            /// <summary>
            /// Meetings back at the burn point after one turn, where the angle equation says nothing: the period sets the speed.
            /// </summary>
            private void MeetAfterOneTurn(double ut, Burn burn, List<InterceptSolution> found)
            {
                if (!TryTarget(burn.Out, out double radius, out double offPlane))
                    return;
                double radial = radius - burn.Radius;
                double miss = Math.Sqrt(radial * radial + offPlane * offPlane);
                if (!(miss <= ThresholdM) || !targetShape.TryTimeAt(targetShape.IntoPlane(burn.Out), ut, out double passUt))
                    return;

                // Passing a little before or after the target still meets it, and needs less of a change.
                double lead = Room(miss) / target.StateAt(passUt).Velocity.Length;
                List<double> passes = new List<double> { passUt };
                if (target.PeriodS is double targetPeriod)
                {
                    // The passes around one period of the active orbit from now need the smallest change.
                    double turns = Math.Max(0, Math.Floor((ut + PeriodS - passUt) / targetPeriod));
                    passes = new List<double> { passUt + turns * targetPeriod, passUt + (turns + 1) * targetPeriod };
                }
                foreach (double pass in passes)
                {
                    foreach (double shift in new[] { -lead, 0, lead })
                    {
                        double time = pass + shift - ut;
                        if (!(time > 0))
                            continue;
                        double axis = Math.Pow(mu * Math.Pow(time / (2 * Math.PI), 2), 1.0 / 3);
                        double speedSquared = mu * (2 / burn.Radius - 1 / axis);
                        if (speedSquared > 0)
                            Keep(found, Try(ut, burn, Math.Sqrt(speedSquared) - burn.Speed, ThresholdM, ut + time));
                    }
                }
            }
        }
    }
}
