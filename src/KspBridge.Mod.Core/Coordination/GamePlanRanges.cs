using System;
using System.Collections.Generic;
using System.Runtime.CompilerServices;
using UnityEngine;

namespace KspBridge.Mod.Core
{
    /// <summary>
    /// Writes to the game for the vessels that have had a plan: their physics range, and unbreakable joints while one of them
    /// is in physics farther away than the game would keep it loaded.
    /// </summary>
    internal sealed class GamePlanRanges : IPlanRanges
    {
        private readonly ConditionalWeakTable<ConfigurableJoint, GameJoint> joints
            = new ConditionalWeakTable<ConfigurableJoint, GameJoint>();
        private readonly List<PartJoint> partJoints = new List<PartJoint>();
        private readonly JointHold hold;

        public GamePlanRanges(Action<string> log) => hold = new JointHold(log);

        public void Extend(IPlanVessel vessel)
        {
            Vessel game = vessel.Vessel;
            if (game != null)
                PlanRange.Extend(game.vesselRanges);
        }

        /// <summary>One physics frame.</summary>
        public void FixedUpdate(PlannedVessels planned)
        {
            if (FlightGlobals.fetch != null)
            {
                Vessel active = FlightGlobals.ActiveVessel;
                foreach (Vessel vessel in FlightGlobals.Vessels)
                {
                    if (vessel == null || !planned.Contains(vessel.persistentId))
                        continue;
                    PlanRange.Extend(vessel.vesselRanges);
                    if (IsHeld(vessel, active))
                        HoldJoints(vessel);
                }
            }
            hold.EndFrame();
        }

        public void ReleaseJoints() => hold.ReleaseAll();

        private static bool IsHeld(Vessel vessel, Vessel active)
        {
            if (active == null)
                return false;
            double distance = Vector3.Distance(vessel.transform.position, active.transform.position);
            double defaultUnload = PhysicsGlobals.Instance.VesselRangesDefault.GetSituationRanges(vessel.situation).unload;
            return JointHold.Holds(ReferenceEquals(vessel, active), vessel.loaded, vessel.packed, distance, defaultUnload);
        }

        private void HoldJoints(Vessel vessel)
        {
            uint id = vessel.persistentId;
            string name = vessel.GetDisplayName();
            foreach (Part part in vessel.parts)
            {
                // Every joint the game makes (attachment, auto strut, strut, docking) is a PartJoint on a part of the vessel.
                part.gameObject.GetComponents(partJoints);
                foreach (PartJoint partJoint in partJoints)
                {
                    if (partJoint.joints == null)
                        continue;
                    foreach (ConfigurableJoint joint in partJoint.joints)
                    {
                        if (joint != null)
                            hold.Hold(id, name, joints.GetValue(joint, j => new GameJoint(j)));
                    }
                }
            }
        }

        private sealed class GameJoint : IBreakableJoint
        {
            private readonly ConfigurableJoint joint;

            public GameJoint(ConfigurableJoint joint) => this.joint = joint;

            public bool Exists => joint != null;

            public float BreakForce
            {
                get => joint.breakForce;
                set => joint.breakForce = value;
            }

            public float BreakTorque
            {
                get => joint.breakTorque;
                set => joint.breakTorque = value;
            }
        }
    }
}
