using KspBridge.Mod.Modules.Flight;
using KspBridge.Mod.Modules.Target;
using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;

namespace KspBridge.Mod.Modules.Maneuver
{
    /// <summary>A node at the given time that gives the asked closest approach.</summary>
    internal sealed class ClosestSolution
    {
        public ClosestSolution(Vec deltaV, double distanceM, double ut)
        {
            DeltaV = deltaV;
            DistanceM = distanceM;
            Ut = ut;
        }

        /// <summary>In the coordinates of the states it was worked out from.</summary>
        public Vec DeltaV { get; }

        /// <summary>The closest approach after the node and its time.</summary>
        public double DistanceM { get; }

        public double Ut { get; }
    }

    /// <summary>What a search for a closest approach correction looked at and found.</summary>
    internal sealed class ClosestResult
    {
        public ClosestResult(IReadOnlyList<double> triedUts, IReadOnlyList<ClosestSolution> found)
        {
            TriedUts = triedUts;
            Found = found;
            Best = found.OrderBy(s => s.DeltaV.Length).FirstOrDefault();
        }

        /// <summary>The closest approach times a node was worked out for.</summary>
        public IReadOnlyList<double> TriedUts { get; }

        /// <summary>Every node tried that gives the distance and keeps to the path condition.</summary>
        public IReadOnlyList<ClosestSolution> Found { get; }

        /// <summary>The found one with the smallest delta-v; null when none was found.</summary>
        public ClosestSolution Best { get; }
    }

    /// <summary>
    /// The delta-v at a node time that makes the next closest approach to the target a given distance, without the game. For
    /// each time of a fine scan it works out a node whose closest approach falls at that time (a Lambert arc to the target,
    /// moved aside by the distance where that costs least), then narrows in around the cheapest ones.
    /// </summary>
    internal static class ClosestCorrection
    {
        private const int ScanCells = 2000;
        private const double ScanPeriods = 3;
        private const int NarrowedMinima = 12;
        private const int NarrowingSteps = 12;
        private const int AimSteps = 6;
        private const int CircleSamples = 36;
        private const int CircleHalvings = 30;

        /// <summary>The part of the distance tolerance the closest approach search may use up.</summary>
        private const double SearchShare = 0.05;

        /// <summary>Velocity step (m/s) that measures how the position at a time depends on the departure velocity.</summary>
        private const double ProbeMps = 1e-3;

        /// <summary>How far the distance after the node may be from the asked one (m).</summary>
        public static double ToleranceM(double distanceM) => Math.Max(1, 0.01 * distanceM);

        public static ClosestResult Solve(RendezvousStates states, double nodeUt, double distanceM)
        {
            Search search = new Search(states, nodeUt, distanceM);
            List<double> tried = new List<double>();
            List<ClosestSolution> found = new List<ClosestSolution>();
            if (!search.CanBeMet)
                return new ClosestResult(tried, found);

            search.Keep(states.Active.Velocity, found);

            double span = ScanPeriods * search.LongerPeriodS;
            double cell = span / ScanCells;
            double[] times = Enumerable.Range(0, ScanCells + 1).Select(i => nodeUt + span * i / ScanCells).ToArray();
            List<ClosestSolution>[] atTime = new List<ClosestSolution>[times.Length];
            Parallel.For(0, times.Length, i => atTime[i] = search.At(times[i]));
            tried.AddRange(times);
            found.AddRange(atTime.SelectMany(s => s));

            double[] costs = atTime.Select(Cost).ToArray();
            int[] minima = Enumerable.Range(0, costs.Length)
                .Where(i => !double.IsPositiveInfinity(costs[i]) && (i == 0 || costs[i] <= costs[i - 1])
                    && (i == costs.Length - 1 || costs[i] <= costs[i + 1]))
                .OrderBy(i => costs[i])
                .Take(NarrowedMinima)
                .ToArray();
            ClosestResult[] narrowed = new ClosestResult[minima.Length];
            Parallel.For(0, minima.Length,
                k => narrowed[k] = Narrow(search, times[minima[k]], costs[minima[k]], cell, nodeUt, nodeUt + span));
            foreach (ClosestResult around in narrowed)
            {
                tried.AddRange(around.TriedUts);
                found.AddRange(around.Found);
            }

            // The node is checked afterwards with the default search, which may read a distance at the edge as outside.
            found = found.OrderBy(s => s.DeltaV.Length).SkipWhile(s => !search.GivesDistanceAsChecked(s)).ToList();
            return new ClosestResult(tried, found);
        }

        /// <summary>Steps to either side of a time, halving the step, towards the smaller delta-v.</summary>
        private static ClosestResult Narrow(Search search, double ut, double cost, double step, double fromUt, double toUt)
        {
            List<double> tried = new List<double>();
            List<ClosestSolution> found = new List<ClosestSolution>();
            for (int i = 0; i < NarrowingSteps; i++)
            {
                step /= 2;
                double centre = ut;
                foreach (double side in new[] { centre - step, centre + step })
                {
                    if (side < fromUt || side > toUt)
                        continue;
                    List<ClosestSolution> there = search.At(side);
                    tried.Add(side);
                    found.AddRange(there);
                    double value = Cost(there);
                    if (value < cost)
                    {
                        cost = value;
                        ut = side;
                    }
                }
            }
            return new ClosestResult(tried, found);
        }

        private static double Cost(List<ClosestSolution> solutions)
            => solutions.Count == 0 ? double.PositiveInfinity : solutions.Min(s => s.DeltaV.Length);

        /// <summary>One node time and distance. It does not change, so the scan reads it from several threads.</summary>
        private sealed class Search
        {
            private readonly Vec position;
            private readonly Vec velocity;
            private readonly double nodeUt;
            private readonly double distance;
            private readonly double mu;
            private readonly double floorRadius;
            private readonly KeplerOrbit target;
            private readonly OrbitTrack targetTrack;

            public Search(RendezvousStates states, double nodeUt, double distanceM)
            {
                position = states.Active.Position;
                velocity = states.Active.Velocity;
                this.nodeUt = nodeUt;
                distance = distanceM;
                mu = states.GravParameter;
                floorRadius = states.BodyRadiusM + states.PathFloorM;
                target = new KeplerOrbit(states.Target.Position, states.Target.Velocity, nodeUt, mu);
                targetTrack = target.Track();

                double ownPeriod = new KeplerOrbit(position, velocity, nodeUt, mu).PeriodS.Value;
                LongerPeriodS = Math.Max(ownPeriod, target.PeriodS ?? 0);
                // A node moves nothing at its own time, so the closest approach cannot be farther than the two are then,
                // and a node below the floor starts below it.
                CanBeMet = distanceM - ToleranceM(distanceM) <= (states.Target.Position - position).Length
                    && position.Length >= floorRadius;
            }

            public bool CanBeMet { get; }

            /// <summary>The longer of the two periods; the active one when the target's orbit is open.</summary>
            public double LongerPeriodS { get; }

            /// <summary>The nodes worked out for a closest approach at this time that meet both conditions.</summary>
            public List<ClosestSolution> At(double ut)
            {
                List<ClosestSolution> found = new List<ClosestSolution>(2);
                if (ut == nodeUt)
                {
                    StopClosing(found);
                    return found;
                }
                OrbitState there = target.StateAt(ut);
                foreach (bool shortWay in new[] { true, false })
                    if (TryAim(ut, there, shortWay, out Vec departure))
                        Keep(departure, found);
                return found;
            }

            /// <summary>Adds the node with this departure velocity when its orbit gives the distance and keeps the path.</summary>
            public void Keep(Vec departure, List<ClosestSolution> found)
            {
                KeplerOrbit after = new KeplerOrbit(position, departure, nodeUt, mu);
                if (!(after.PeriodS is double period))
                    return;
                OrbitTrack track = after.Track();
                // The search may read a distance up to its own tolerance too large, which must not pass the lower edge.
                double searchTolerance = SearchShare * ToleranceM(distance);
                Approach approach = ClosestApproach.Find(track, targetTrack, nodeUt, nodeUt + period, searchTolerance, 0);
                if (approach.DistanceM >= distance - ToleranceM(distance) + searchTolerance
                    && approach.DistanceM <= distance + ToleranceM(distance)
                    && RendezvousPath.Holds(track, nodeUt, approach.Ut, floorRadius))
                    found.Add(new ClosestSolution(departure - velocity, approach.DistanceM, approach.Ut));
            }

            public bool GivesDistanceAsChecked(ClosestSolution solution)
            {
                KeplerOrbit after = new KeplerOrbit(position, velocity + solution.DeltaV, nodeUt, mu);
                Approach approach = ClosestApproach.Find(after.Track(), targetTrack, nodeUt, nodeUt + after.PeriodS.Value);
                return Math.Abs(approach.DistanceM - distance) <= ToleranceM(distance);
            }

            /// <summary>The closest approach at the node time itself: the two are the distance apart and stop closing there.</summary>
            private void StopClosing(List<ClosestSolution> found)
            {
                OrbitState there = target.StateAt(nodeUt);
                Vec offset = position - there.Position;
                if (!(Math.Abs(offset.Length - distance) <= ToleranceM(distance)))
                    return;
                Vec away = offset.Normalized();
                double closing = Vec.Dot(velocity - there.Velocity, away);
                if (closing < 0)
                    Keep(velocity - away * closing, found);
            }

            /// <summary>
            /// The departure velocity whose closest approach is at <paramref name="ut"/>: the miss there is the asked distance,
            /// square to the relative velocity, on the side that needs the least delta-v.
            /// </summary>
            private bool TryAim(double ut, OrbitState there, bool shortWay, out Vec departure)
            {
                if (!Lambert.TryDepartureVelocity(position, there.Position, ut - nodeUt, mu, shortWay, out departure))
                    return false;
                Vec wanted = Vec.Zero;
                OrbitState own = Arrival(departure, ut);
                for (int i = 0; i < AimSteps; i++)
                {
                    Vec miss = own.Position - there.Position;
                    Vec passing = own.Velocity - there.Velocity;
                    if (i > 0 && (miss - wanted).Length < 1e-3 && Math.Abs(Vec.Dot(miss, passing.Normalized())) < 1e-2)
                        break;
                    if (!TrySensitivity(departure, ut, own.Position, out Inverse perMetre))
                        return false;
                    wanted = Cheapest(departure - velocity - perMetre.Times(miss), perMetre, passing);
                    departure += perMetre.Times(wanted - miss);
                    own = Arrival(departure, ut);
                }
                return Math.Abs((own.Position - there.Position).Length - distance) <= ToleranceM(distance);
            }

            private OrbitState Arrival(Vec departure, double ut) => new KeplerOrbit(position, departure, nodeUt, mu).StateAt(ut);

            /// <summary>The change of departure velocity per change of position at <paramref name="ut"/>.</summary>
            private bool TrySensitivity(Vec departure, double ut, Vec arrival, out Inverse perMetre)
            {
                Vec Column(Vec step) => (Arrival(departure + step, ut).Position - arrival) * (1 / ProbeMps);

                return Inverse.TryOf(Column(new Vec(ProbeMps, 0, 0)), Column(new Vec(0, ProbeMps, 0)),
                    Column(new Vec(0, 0, ProbeMps)), out perMetre);
            }

            /// <summary>
            /// The miss of the asked length, square to the passing velocity, that makes the delta-v
            /// <paramref name="withoutMiss"/> + <paramref name="perMetre"/>·miss shortest.
            /// </summary>
            private Vec Cheapest(Vec withoutMiss, Inverse perMetre, Vec passing)
            {
                if (distance == 0)
                    return Vec.Zero;
                Vec axis = Math.Abs(passing.X) <= Math.Abs(passing.Y) && Math.Abs(passing.X) <= Math.Abs(passing.Z)
                    ? new Vec(1, 0, 0)
                    : Math.Abs(passing.Y) <= Math.Abs(passing.Z) ? new Vec(0, 1, 0) : new Vec(0, 0, 1);
                Vec first = NodeFrame.Cross(passing, axis).Normalized() * distance;
                Vec second = NodeFrame.Cross(passing, first).Normalized() * distance;
                Vec a = perMetre.Times(first);
                Vec b = perMetre.Times(second);

                double Length(double angle) => (withoutMiss + a * Math.Cos(angle) + b * Math.Sin(angle)).Length;

                double step = 2 * Math.PI / CircleSamples;
                double best = 0;
                for (int i = 1; i < CircleSamples; i++)
                    if (Length(step * i) < Length(best))
                        best = step * i;
                for (int i = 0; i < CircleHalvings; i++)
                {
                    step /= 2;
                    if (Length(best - step) < Length(best))
                        best -= step;
                    else if (Length(best + step) < Length(best))
                        best += step;
                }
                return first * Math.Cos(best) + second * Math.Sin(best);
            }
        }

        /// <summary>The inverse of a 3×3 matrix given by its columns, kept as its rows.</summary>
        private readonly struct Inverse
        {
            private readonly Vec x;
            private readonly Vec y;
            private readonly Vec z;

            private Inverse(Vec x, Vec y, Vec z)
            {
                this.x = x;
                this.y = y;
                this.z = z;
            }

            public static bool TryOf(Vec a, Vec b, Vec c, out Inverse inverse)
            {
                Vec bc = NodeFrame.Cross(b, c);
                double determinant = Vec.Dot(a, bc);
                double scale = 1 / determinant;
                inverse = new Inverse(bc * scale, NodeFrame.Cross(c, a) * scale, NodeFrame.Cross(a, b) * scale);
                return determinant != 0 && !double.IsNaN(scale) && !double.IsInfinity(scale);
            }

            public Vec Times(Vec v) => new Vec(Vec.Dot(x, v), Vec.Dot(y, v), Vec.Dot(z, v));
        }
    }
}
