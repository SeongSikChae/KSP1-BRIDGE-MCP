using KspBridge.Mod.Modules.Flight;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Target
{
    /// <summary>
    /// set_target, clear_target and get_target from the arguments to the answer (C01-E2). Setting and clearing are refused while
    /// a plan runs.
    /// </summary>
    internal sealed class TargetCommands
    {
        /// <summary>
        /// The farthest a docking port can be targeted: beyond it the game replaces a port target with that port's vessel.
        /// </summary>
        private const double MaxPortDistanceM = 200;

        private readonly ITargetWorld world;
        private readonly bool isPlanRunning;

        public TargetCommands(ITargetWorld world, bool isPlanRunning)
        {
            this.world = world;
            this.isPlanRunning = isPlanRunning;
        }

        public Dictionary<string, object> Set(Dictionary<string, object> args)
        {
            RequireNoPlan();
            TargetRequest request = TargetRequest.Read(args);
            RequireTargetable(request);
            world.SetTarget(request);
            return Get();
        }

        public Dictionary<string, object> Clear()
        {
            RequireNoPlan();
            world.ClearTarget();
            return Get();
        }

        /// <summary>
        /// Every field is null without a target. With a vessel or port target and a node, outside a plan, the game first
        /// recomputes its flight plan.
        /// </summary>
        public Dictionary<string, object> Get()
        {
            TargetIdentity target = CurrentTarget.Read(world);
            if (target != null && !target.IsBody)
                RefreshFlightPlan();
            RelativeObservation observation = target == null ? null : Observe();
            ClosestReport closest = target == null ? null : ReportClosest(target);
            return new Dictionary<string, object>
            {
                ["target"] = target?.Item(),
                ["distance_m"] = observation?.DistanceM,
                ["relative_speed_mps"] = observation?.RelativeSpeedMps,
                ["closing_speed_mps"] = observation?.ClosingSpeedMps,
                ["port"] = observation?.Port?.Item(),
                ["closest"] = closest?.Closest,
                ["closest_unavailable"] = closest?.Unavailable,
            };
        }

        /// <summary>
        /// The game keeps the orbit after a node from when it last computed the flight plan, and thrust does not make it
        /// compute again. While a plan runs it is left alone: a running burn measures what is left against that orbit.
        /// </summary>
        private void RefreshFlightPlan()
        {
            if (!isPlanRunning && world.ReadNodes().Count > 0)
                world.UpdateFlightPlan();
        }

        private ClosestReport ReportClosest(TargetIdentity target)
            => target.IsBody
                ? ClosestReport.ForBodyTarget()
                : ClosestReport.ForCraftTarget(world.ReadUniversalTime(), world.ReadNodes(), world.ReadActiveCraft(),
                    world.ReadTargetCraft());

        private RelativeObservation Observe()
        {
            TargetStateFacts state = world.ReadTargetState();
            return RelativeObservation.Of(SelfReference.Choose(world.ReadOwnControl()),
                RelativeObservation.AbsoluteVelocity(world.ReadActiveOrbitVelocities()), state.Position, state.PortAxis,
                RelativeObservation.AbsoluteVelocity(state.OrbitVelocities));
        }

        private void RequireNoPlan()
        {
            if (isPlanRunning)
                throw TargetRejection.PlanRunning();
        }

        private void RequireTargetable(TargetRequest request)
        {
            switch (request)
            {
                case TargetRequest.ForVessel vessel:
                    RequireTargetableVessel(vessel.VesselId);
                    break;
                case TargetRequest.ForPort port:
                    RequireTargetablePort(port.PartId, port.ModuleIndex);
                    break;
                case TargetRequest.ForBody body:
                    RequireTargetableBody(body.Name);
                    break;
            }
        }

        private void RequireTargetableVessel(uint vesselId)
        {
            bool? isActive = world.IsActiveVessel(vesselId);
            if (isActive == null)
                throw TargetRejection.VesselMissing(vesselId);
            if (isActive.Value)
                throw TargetRejection.VesselIsActive(vesselId);
        }

        private void RequireTargetablePort(uint partId, double moduleIndex)
        {
            PartFacts part = world.FindPart(partId);
            if (part == null)
                throw TargetRejection.PartMissing(partId);
            if (!part.IsLoaded)
                throw TargetRejection.PartNotLoaded(partId);
            if (part.IsOnActiveVessel)
                throw TargetRejection.PartOfActiveVessel(partId);

            foreach (PortPose port in part.Ports)
            {
                if (port.ModuleIndex != moduleIndex)
                    continue;
                Vec fromActive = port.Node.Position - world.ReadActiveVesselPosition();
                if (fromActive.Length > MaxPortDistanceM)
                    throw TargetRejection.PortTooFar(partId, MaxPortDistanceM);
                return;
            }
            throw TargetRejection.NotDockingPort(partId, moduleIndex);
        }

        private void RequireTargetableBody(string name)
        {
            BodyFacts body = world.FindBody(name);
            if (body == null)
                throw TargetRejection.BodyMissing();
            if (body.IsMainBody || (body.HasOrbit && body.IsAboveMainBody))
                throw TargetRejection.BodyNotTargetable(name);
        }
    }
}
