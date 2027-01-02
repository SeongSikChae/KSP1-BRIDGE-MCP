using KspBridge.Mod.Modules.Control;
using KspBridge.Mod.Modules.Flight;
using KspBridge.Mod.Modules.Target;
using System;
using UnityEngine;
using Pose = KspBridge.Mod.Modules.Target.Pose;

namespace KspBridge.Mod.Modules.Docking
{
    /// <summary>The part of the step dock that touches the game.</summary>
    internal sealed class GameDockWorld : IDockWorld
    {
        private readonly Vessel vessel;

        public GameDockWorld(Vessel vessel) => this.vessel = vessel;

        public DockTarget ReadTarget()
        {
            ActiveTarget target = TargetAccess.Read(vessel);
            if (target == null)
                return null;
            if (target.Kind != ActiveTargetKind.Port)
                return DockTarget.NotAPort();
            if (!target.Vessel.loaded)
                return DockTarget.UnloadedPort();
            return DockTarget.LoadedPort(Facts(target.Port), target.Vessel,
                target.Vessel.orbit.referenceBody == vessel.orbit.referenceBody, target.Vessel.packed);
        }

        public DockPort ReadControlPort(uint partId, double moduleIndex)
        {
            foreach (Part part in vessel.parts)
            {
                if (part.persistentId != partId)
                    continue;
                return moduleIndex < part.Modules.Count && part.Modules[(int)moduleIndex] is ModuleDockingNode port
                    ? Facts(port)
                    : null;
            }
            return null;
        }

        public bool ReadIsOnSurface()
            => vessel.situation == Vessel.Situations.LANDED || vessel.situation == Vessel.Situations.SPLASHED
                || vessel.situation == Vessel.Situations.PRELAUNCH;

        public bool ReadIsControllable() => vessel.IsControllable;

        public bool ReadIsPhysicsWarp() => TimeWarp.WarpMode == TimeWarp.Modes.LOW && TimeWarp.CurrentRate > 1;

        public DockMotion ReadMotion(DockPort control)
        {
            Transform node = Module(control).nodeTransform;
            TargetMotion target = TargetAccess.ReadMotion(vessel);
            return new DockMotion(new Pose(ToVec(node.position), ToVec(node.forward)), TargetAccess.AbsoluteVelocity(vessel),
                target.Position, target.PortAxis.Value, target.Velocity);
        }

        public DockCraft ReadCraft()
        {
            VesselAttitude attitude = VesselReader.Read(vessel);
            Vec right = attitude.Right;
            Vec nose = attitude.Nose;
            Vec top = attitude.Top;
            // The game's X input drives the right axis, its Z the nose and its Y the top.
            Vec forward = new Vec(
                RcsAcceleration(right, module => module.enableX),
                RcsAcceleration(nose, module => module.enableZ),
                RcsAcceleration(top, module => module.enableY));
            Vec backward = new Vec(
                RcsAcceleration(-right, module => module.enableX),
                RcsAcceleration(-nose, module => module.enableZ),
                RcsAcceleration(-top, module => module.enableY));
            return new DockCraft(attitude, VesselReader.Torque(vessel), forward, backward);
        }

        public void TakeControlFrom(DockPort control) => Module(control).MakeReferenceTransform();

        public void TurnSasOff()
        {
            if (vessel.ActionGroups[KSPActionGroup.SAS])
                vessel.ActionGroups.SetGroup(KSPActionGroup.SAS, false);
        }

        public void TurnRcsOn()
        {
            if (!vessel.ActionGroups[KSPActionGroup.RCS])
                vessel.ActionGroups.SetGroup(KSPActionGroup.RCS, true);
        }

        public void WriteThrottle(double throttle) => ThrottleControl.Write(vessel, throttle);

        /// <summary>
        /// The acceleration (m/s²) full translation input gives along a direction. As ModuleRCS does it, each nozzle fires by how
        /// far it points against the direction, and pushes opposite to where it points.
        /// </summary>
        private double RcsAcceleration(Vec direction, Func<ModuleRCS, bool> answersAxis)
        {
            bool isPrecise = FlightInputHandler.fetch != null && FlightInputHandler.fetch.precisionMode;
            Vector3 centerOfMass = vessel.CurrentCoM;
            double force = 0;
            foreach (Part part in vessel.parts)
            {
                for (int i = 0; i < part.Modules.Count; i++)
                {
                    if (!(part.Modules[i] is ModuleRCS rcs) || !answersAxis(rcs) || !CanFire(rcs, part))
                        continue;
                    double full = rcs.thrusterPower * (rcs.thrustPercentage * 0.01)
                        * rcs.atmosphereCurve.Evaluate((float)part.staticPressureAtm) / rcs.atmosphereCurve.Evaluate(0);
                    foreach (Transform nozzle in rcs.thrusterTransforms)
                    {
                        if (!nozzle.gameObject.activeInHierarchy)
                            continue;
                        Vector3 exhaust = rcs.useZaxis ? nozzle.forward : nozzle.up;
                        double along = -Vec.Dot(ToVec(exhaust), direction);
                        if (!(along > 0))
                            continue;
                        double share = Math.Min(1, along);
                        if (rcs.fullThrust && share >= rcs.fullThrustMin)
                            share = 1;
                        if (isPrecise)
                            share *= PrecisionShare(rcs, nozzle, exhaust, centerOfMass);
                        force += along * share * full;
                    }
                }
            }
            return force / vessel.GetTotalMass();
        }

        private static bool CanFire(ModuleRCS rcs, Part part)
            => rcs.moduleIsEnabled && rcs.rcsEnabled && !rcs.isJustForShow && !rcs.flameout
                && (!part.ShieldedFromAirstream || rcs.shieldedCanThrust);

        private static double PrecisionShare(ModuleRCS rcs, Transform nozzle, Vector3 exhaust, Vector3 centerOfMass)
        {
            if (!rcs.useLever)
                return rcs.precisionFactor;
            float lever = rcs.GetLeverDistance(nozzle, -exhaust, centerOfMass);
            return lever > 1 ? 1 / lever : 1;
        }

        private static DockPort Facts(ModuleDockingNode port)
            => new DockPort(port, port.fsm.currentStateName, port.nodeTypes, port.gendered, port.genderFemale, port.snapRotation,
                port.snapOffset);

        private static ModuleDockingNode Module(DockPort port) => (ModuleDockingNode)port.Identity;

        private static Vec ToVec(Vector3 v) => new Vec(v.x, v.y, v.z);
    }
}
