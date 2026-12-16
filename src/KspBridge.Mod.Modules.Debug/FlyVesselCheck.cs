using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Debug
{
    /// <summary>One entry of the game's vessel list, with the values that decide whether the game saves it.</summary>
    public sealed class SaveCandidate
    {
        public uint PersistentId;

        /// <summary>Vessel.state is DEAD.</summary>
        public bool Destroyed;

        public bool IsPersistent;
        public bool IsCommandable;
    }

    /// <summary>What is known about the vessel debug_fly_vessel was asked to open (filled by DebugModule).</summary>
    public sealed class FlyFacts
    {
        public bool Found;

        /// <summary>DiscoveryInfo.Level is Owned.</summary>
        public bool Owned;

        public bool Active;
        public bool InFlight;

        /// <summary>The game's saved vessel list (FindSavedIndex) has the vessel.</summary>
        public bool InSavedState;

        public string Name;
    }

    /// <summary>Decides debug_fly_vessel (pure): reading the id, finding the vessel in the list the game saves, and open or refuse.</summary>
    public static class FlyVesselCheck
    {
        /// <summary>The reason the number is not a vessel id (an integer 0..4294967295), or null with the id.</summary>
        public static string ReadId(double raw, out uint id)
        {
            id = 0;
            if (double.IsNaN(raw) || raw < 0 || raw > uint.MaxValue || raw != Math.Floor(raw))
                return "'id' must be a vessel id from debug_list_vessels (an integer 0..4294967295)";
            id = (uint)raw;
            return null;
        }

        /// <summary>
        /// The index of the vessel in the list the game saves (FlightState's constructor), or -1 when it is not in it. The game walks the
        /// vessel list from the end and leaves out destroyed vessels; when the vessel budget is not -1 it then drops, from the first
        /// vessels of the list on, those that are neither persistent nor commandable until the budget holds. The order is the order
        /// of the vessel list.
        /// </summary>
        public static int FindSavedIndex(IList<SaveCandidate> vessels, int maxVessels, uint id)
        {
            List<SaveCandidate> kept = new List<SaveCandidate>();
            for (int i = vessels.Count - 1; i >= 0; i--)
            {
                if (!vessels[i].Destroyed)
                    kept.Add(vessels[i]);
            }
            if (maxVessels != -1)
            {
                for (int i = kept.Count - 1; i >= 0 && kept.Count > maxVessels; i--)
                {
                    if (!kept[i].IsPersistent && !kept[i].IsCommandable)
                        kept.RemoveAt(i);
                }
            }
            kept.Reverse();
            for (int i = 0; i < kept.Count; i++)
            {
                if (kept[i].PersistentId == id)
                    return i;
            }
            return -1;
        }

        /// <param name="clearToSaveResult">FlightGlobals.ClearToSave result name; only used in flight for a vessel that is not active, with force false.</param>
        public static SwitchDecision Decide(FlyFacts target, bool force, string clearToSaveResult)
        {
            if (target == null || !target.Found)
                return SwitchDecision.Of(SwitchOutcome.Reject, "no vessel has this id");
            if (target.InFlight && !target.Active && !force && clearToSaveResult != VesselSwitchCheck.Clear)
                return SwitchDecision.Of(SwitchOutcome.Reject, "the game does not allow leaving the flight now (" + clearToSaveResult + "); pass " +
                                                               "force=true to open the vessel anyway");
            if (!target.Owned)
                return SwitchDecision.Of(SwitchOutcome.Reject, "vessel '" + target.Name + "' is not owned by the player");
            if (target.Active)
                return SwitchDecision.Of(SwitchOutcome.Already);
            if (!target.InSavedState)
                return SwitchDecision.Of(SwitchOutcome.Reject, "vessel '" + target.Name + "' is not in the game state the game would save, " +
                                                               "so the flight cannot be opened with it");
            return SwitchDecision.Of(SwitchOutcome.Proceed);
        }
    }
}
