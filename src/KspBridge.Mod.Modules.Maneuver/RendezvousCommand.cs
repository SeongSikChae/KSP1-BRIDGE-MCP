using KspBridge.Mod.Core;
using KspBridge.Mod.Modules.Flight;
using KspBridge.Mod.Modules.Target;
using System;
using System.Globalization;

namespace KspBridge.Mod.Modules.Maneuver
{
    /// <summary>create_node with goal.intercept or goal.closest: what is refused, in which order, and how the node is made.</summary>
    internal sealed class RendezvousCommand
    {
        /// <summary>The largest relative inclination (°) an intercept is planned across.</summary>
        private const double MaxInclinationDeg = 1;

        private readonly IRendezvousWorld world;

        public RendezvousCommand(IRendezvousWorld world) => this.world = world;

        /// <summary>Adds the node and returns it; bad_request (and no node) when it cannot be made.</summary>
        public ManeuverNode Create(CreateNodeArgs args)
        {
            world.UpdateFlightPlan();
            ReferenceOrbit reference = world.ReadReferenceOrbit();
            string refusal = RendezvousRefusal.Judge(world.ReadTarget(), reference);
            if (refusal != null)
                throw BridgeException.BadRequest(refusal);
            bool onSurface = world.ReadActiveOnSurface();
            NodeTime.RequireOffSurface(onSurface);
            // The time of a closest goal is the node time; an intercept goal reads it as where its search starts.
            if (args.Goal == NodeGoalKind.Closest)
                return CreateCorrection(args.ClosestDistanceM,
                    NodeTime.Resolve(args, world.ReadUniversalTime(), world.ReadLastNodeUt(), onSurface, reference));
            return CreateIntercept(args, reference);
        }

        private ManeuverNode CreateCorrection(double distanceM, double ut)
        {
            RendezvousStates states = world.ReadStates(ut);
            ClosestSolution best = ClosestCorrection.Solve(states, ut, distanceM).Best;
            if (best == null)
                throw BridgeException.BadRequest("no delta-v at this node time brings the closest approach to " + Text(distanceM) +
                                                 " m while staying above the atmosphere or terrain");

            NodeFrame frame = NodeFrame.At(states.Active.Position, states.Active.Velocity);
            return AddChecked(states, ut, frame.RadialOf(best.DeltaV), frame.NormalOf(best.DeltaV), frame.ProgradeOf(best.DeltaV),
                distance => Math.Abs(distance - distanceM) <= ClosestCorrection.ToleranceM(distanceM)
                    ? null
                    : "the closest approach on the game's orbit after the node is " + Text(distance) + " m, not " + Text(distanceM) + " m");
        }

        private ManeuverNode CreateIntercept(CreateNodeArgs args, ReferenceOrbit reference)
        {
            double now = world.ReadUniversalTime();
            double? lastNodeUt = world.ReadLastNodeUt();
            RendezvousStates states = world.ReadStates(now);
            double inclination = InterceptSearch.RelativeInclinationDeg(states);
            if (!(inclination <= MaxInclinationDeg))
                throw BridgeException.BadRequest("the target's orbit plane differs from the reference orbit plane by " +
                                                 Text(inclination) + "°, more than " + Text(MaxInclinationDeg) +
                                                 "°; intercept does not change the plane");

            double startUt = NodeTime.SearchStart(args, now, lastNodeUt, reference);
            double? targetPeriod = new KeplerOrbit(states.Target.Position, states.Target.Velocity, now, states.GravParameter).PeriodS;
            InterceptSolution best = SearchWindow.For(startUt, now, lastNodeUt, reference, targetPeriod) is SearchWindow window
                ? InterceptSearch.Solve(states, now, window).Best
                : null;
            if (best == null)
                throw BridgeException.BadRequest("no prograde burn in the search window brings the closest approach within " +
                                                 Text(InterceptSearch.ThresholdM) + " m while staying above the atmosphere or terrain");

            return AddChecked(states, best.Ut, 0, 0, best.ProgradeMps,
                distance => distance <= InterceptSearch.ThresholdM
                    ? null
                    : "the closest approach on the game's orbit after the node is " + Text(distance) + " m, more than " +
                      Text(InterceptSearch.ThresholdM) + " m");
        }

        /// <summary>Adds the node and keeps it only when the game's orbit after it does what was asked.</summary>
        /// <param name="judgeDistance">Why the closest approach distance does not do; null when it does.</param>
        private ManeuverNode AddChecked(RendezvousStates states, double ut, double radialMps, double normalMps, double progradeMps,
            Func<double, string> judgeDistance)
        {
            IRendezvousNode node = world.AddNode(ut);
            try
            {
                node.SetDeltaV(radialMps, normalMps, progradeMps);
                string failure = Failure(node.ReadAfter(), states, ut, judgeDistance);
                if (failure != null)
                    throw BridgeException.BadRequest(failure);
                return node.Node;
            }
            catch (Exception e)
            {
                node.Remove();
                if (e is BridgeException)
                    throw;
                throw BridgeException.BadRequest("the node could not be checked: " + e.Message);
            }
        }

        /// <summary>Why the game's orbit after the node does not do what was asked; null when it does.</summary>
        private string Failure(NodeAfter after, RendezvousStates states, double nodeUt, Func<double, string> judgeDistance)
        {
            if (after == null)
                return NodeInfo.NoAfterReason;
            if (!(after.Orbit.PeriodS is double period))
                return "the game's orbit after the node is open, so it has no closest approach";
            if (!after.IsAroundTargetBody)
                return "the game's orbit after the node goes around another body than the target's";

            // The same search over the same window as get_target after this node.
            double from = Math.Max(world.ReadUniversalTime(), nodeUt);
            Approach approach = ClosestApproach.Find(after.Orbit, after.Target, from, from + period);
            string miss = judgeDistance(approach.DistanceM);
            if (miss != null)
                return miss;
            if (!RendezvousPath.Holds(after.Orbit, nodeUt, approach.Ut, states.BodyRadiusM + states.PathFloorM))
                return "the game's orbit after the node goes below the atmosphere or terrain before the closest approach";
            return null;
        }

        private static string Text(double value) => value.ToString("0.###", CultureInfo.InvariantCulture);
    }
}
