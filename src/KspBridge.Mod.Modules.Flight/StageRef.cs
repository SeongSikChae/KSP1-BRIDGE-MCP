using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Flight
{
    /// <summary>A part that has a staging icon (editor_get_stages rule): its stage number and whether it has fired.</summary>
    public readonly struct StagedPart
    {
        public StagedPart(int stage, bool activated)
        {
            Stage = stage;
            Activated = activated;
        }

        public int Stage { get; }

        /// <summary>Part.State is ACTIVE or DEACTIVATED (fired); false while IDLE.</summary>
        public bool Activated { get; }
    }

    public readonly struct StageRefResult
    {
        public StageRefResult(int? lastActivated, int? next)
        {
            LastActivated = lastActivated;
            Next = next;
        }

        public int? LastActivated { get; }
        public int? Next { get; }

        /// <summary>The stage the default answer shows: the larger of the last activated and the next stage, or the one that exists.</summary>
        public int? Reference => !Next.HasValue || LastActivated > Next ? LastActivated : Next;
    }

    /// <summary>
    /// Last activated / next / reference stage. The last activated stage is the highest stage number of the fired icon parts,
    /// capped at currentStage; it is null when no fired icon part remains. currentStage is not used as it is because after
    /// docking or undocking it can be a number that no part has. It still caps the part numbers because they can stay above it:
    /// on a vessel that is not active, firing a stage does not renumber the parts fired earlier. The next stage is the highest
    /// stage of the icon parts that have not fired.
    /// </summary>
    public static class StageRef
    {
        public static StageRefResult Judge(int currentStage, IEnumerable<StagedPart> stagedParts)
        {
            int? highestFired = null;
            int? next = null;
            foreach (StagedPart part in stagedParts)
            {
                if (part.Activated)
                {
                    if (!highestFired.HasValue || part.Stage > highestFired.Value)
                        highestFired = part.Stage;
                }
                else if (!next.HasValue || part.Stage > next.Value)
                    next = part.Stage;
            }
            return new StageRefResult(highestFired > currentStage ? currentStage : highestFired, next);
        }
    }
}
