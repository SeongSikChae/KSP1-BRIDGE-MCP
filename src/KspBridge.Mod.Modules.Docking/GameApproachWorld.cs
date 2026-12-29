using KspBridge.Mod.Core;
using KspBridge.Mod.Modules.Control;
using KspBridge.Mod.Modules.Flight;
using KspBridge.Mod.Modules.Target;
using UnityEngine;

namespace KspBridge.Mod.Modules.Docking
{
    /// <summary>The part of the step approach that touches the game.</summary>
    internal sealed class GameApproachWorld : IApproachWorld
    {
        private readonly Vessel vessel;
        private readonly EventLog events;
        private readonly int planId;

        public GameApproachWorld(Vessel vessel, EventLog events, int planId)
        {
            this.vessel = vessel;
            this.events = events;
            this.planId = planId;
        }

        public ApproachTarget ReadTarget()
        {
            ActiveTarget target = TargetAccess.Read(vessel);
            if (target == null)
                return null;
            if (target.Kind == ActiveTargetKind.Body)
                return ApproachTarget.Body();
            return ApproachTarget.Craft((object)target.Port ?? target.Vessel, target.Vessel.loaded,
                target.Vessel.orbit.referenceBody == vessel.orbit.referenceBody, IsOnSurface(target.Vessel));
        }

        public bool ReadIsOnSurface() => IsOnSurface(vessel);

        public bool ReadIsControllable() => vessel.IsControllable;

        public bool ReadHasRunningEngine()
        {
            foreach (Part part in vessel.parts)
                for (int i = 0; i < part.Modules.Count; i++)
                    if (part.Modules[i] is ModuleEngines engine && engine.isOperational)
                        return true;
            return false;
        }

        public ApproachMotion ReadMotion()
        {
            TargetMotion target = TargetAccess.ReadMotion(vessel);
            return new ApproachMotion(TargetAccess.ReadOwnPose(vessel), TargetAccess.AbsoluteVelocity(vessel), target.Position,
                target.PortAxis, target.Velocity);
        }

        public ApproachCraft ReadCraft()
            => new ApproachCraft(VesselReader.Read(vessel), VesselReader.Torque(vessel), ReadThrust(), vessel.GetTotalMass());

        public void TurnSasOff()
        {
            if (vessel.ActionGroups[KSPActionGroup.SAS])
                vessel.ActionGroups.SetGroup(KSPActionGroup.SAS, false);
        }

        public void WriteThrottle(double throttle) => ThrottleControl.Write(vessel, throttle);

        public void CutThrottleAtEnd(IPlanScope plan) => ThrottleControl.CutAtEnd(plan, events, planId);

        /// <summary>An engine pushes against the forward of each of its thrust transforms, by that transform's share.</summary>
        private Vec ReadThrust()
        {
            Vec thrust = Vec.Zero;
            foreach (Part part in vessel.parts)
            {
                for (int i = 0; i < part.Modules.Count; i++)
                {
                    if (!(part.Modules[i] is ModuleEngines engine) || !engine.isOperational)
                        continue;
                    double full = engine.MaxThrustOutputVac(true);
                    for (int j = 0; j < engine.thrustTransforms.Count; j++)
                    {
                        Vector3 back = engine.thrustTransforms[j].forward;
                        thrust -= new Vec(back.x, back.y, back.z) * (full * engine.thrustTransformMultipliers[j]);
                    }
                }
            }
            return thrust;
        }

        private static bool IsOnSurface(Vessel craft)
            => craft.situation == Vessel.Situations.LANDED || craft.situation == Vessel.Situations.SPLASHED
                || craft.situation == Vessel.Situations.PRELAUNCH;
    }
}
