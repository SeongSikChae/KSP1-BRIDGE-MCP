using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Core
{
    /// <summary>The break limits of one joint between parts; one instance per joint.</summary>
    internal interface IBreakableJoint
    {
        /// <summary>False once the game has destroyed the joint.</summary>
        bool Exists { get; }

        float BreakForce { get; set; }

        float BreakTorque { get; set; }
    }

    /// <summary>
    /// Keeps joints from breaking and remembers the game's limits. A joint stays held for as long as <see cref="Hold"/> is
    /// called for it on every physics frame; <see cref="EndFrame"/> gives the others their limits back.
    /// </summary>
    internal sealed class JointHold
    {
        private readonly Dictionary<IBreakableJoint, Held> held = new Dictionary<IBreakableJoint, Held>();
        private readonly List<KeyValuePair<IBreakableJoint, Held>> released = new List<KeyValuePair<IBreakableJoint, Held>>();
        private readonly Action<string> log;
        private int frame;

        public JointHold(Action<string> log) => this.log = log;

        /// <summary>
        /// Whether the joints of a vessel that has had a plan are to be held: it is in physics farther from the active vessel
        /// than the game would keep it loaded.
        /// </summary>
        public static bool Holds(bool active, bool loaded, bool packed, double distanceM, double defaultUnloadM)
            => !active && loaded && !packed && distanceM > defaultUnloadM;

        public void Hold(uint vesselId, string vesselName, IBreakableJoint joint)
        {
            bool known = held.TryGetValue(joint, out Held entry);
            float force = joint.BreakForce;
            float torque = joint.BreakTorque;
            // A finite limit is the game's: not held yet, or set again by the game while held.
            bool forceFinite = !float.IsInfinity(force);
            bool torqueFinite = !float.IsInfinity(torque);
            if (!known && !forceFinite && !torqueFinite)
                return;
            if (forceFinite)
            {
                entry.Force = force;
                joint.BreakForce = float.PositiveInfinity;
            }
            if (torqueFinite)
            {
                entry.Torque = torque;
                joint.BreakTorque = float.PositiveInfinity;
            }
            entry.VesselId = vesselId;
            entry.VesselName = vesselName;
            entry.Frame = frame;
            held[joint] = entry;
        }

        /// <summary>Releases every joint that <see cref="Hold"/> was not called for since the last call of this.</summary>
        public void EndFrame()
        {
            foreach (KeyValuePair<IBreakableJoint, Held> pair in held)
            {
                if (pair.Value.Frame != frame)
                    released.Add(pair);
            }
            frame++;
            if (released.Count == 0)
                return;
            Restore();
            released.Clear();
        }

        public void ReleaseAll()
        {
            frame++;
            EndFrame();
        }

        /// <summary>Writes the limits back and logs one line per vessel.</summary>
        private void Restore()
        {
            Dictionary<uint, (string Name, int Restored, int Differing)> vessels
                = new Dictionary<uint, (string Name, int Restored, int Differing)>();
            foreach (KeyValuePair<IBreakableJoint, Held> pair in released)
            {
                IBreakableJoint joint = pair.Key;
                Held entry = pair.Value;
                held.Remove(joint);
                if (!joint.Exists)
                    continue;
                if (entry.Force is float force)
                    joint.BreakForce = force;
                if (entry.Torque is float torque)
                    joint.BreakTorque = torque;
                bool differs = (entry.Force.HasValue && joint.BreakForce != entry.Force.Value)
                    || (entry.Torque.HasValue && joint.BreakTorque != entry.Torque.Value);
                vessels.TryGetValue(entry.VesselId, out (string Name, int Restored, int Differing) count);
                vessels[entry.VesselId] = (entry.VesselName, count.Restored + 1, count.Differing + (differs ? 1 : 0));
            }
            foreach ((string name, int restored, int differing) in vessels.Values)
                log("joint limits restored on " + name + ": " + restored + " joints, " + differing + " differ from the recorded limits");
        }

        private struct Held
        {
            public float? Force;
            public float? Torque;
            public uint VesselId;
            public string VesselName;
            public int Frame;
        }
    }
}
