using KspBridge.Mod.Modules.Flight;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Target
{
    /// <summary>
    /// The game as the target module sees it. What it reads comes as values that do not change after they are read, except that
    /// an <see cref="OrbitTrack"/> asks the game's orbit when it is evaluated, so it is used only within the call that read it.
    /// Setting and clearing the target and recomputing the flight plan are the only changes.
    /// </summary>
    internal interface ITargetWorld
    {
        /// <summary>What the own reference point and axis of the active vessel are chosen from.</summary>
        OwnControlFacts ReadOwnControl();

        /// <summary>Every vessel of the game's vessel list but the active one, in the game's order.</summary>
        IReadOnlyList<VesselFacts> ReadOtherVessels();

        /// <summary>Position of the active vessel's own transform.</summary>
        Vec ReadActiveVesselPosition();

        /// <summary>Whether the vessel with this id is the active one; null when the game's vessel list has no such vessel.</summary>
        bool? IsActiveVessel(uint vesselId);

        /// <summary>The part with this id on any vessel; null when no vessel has it.</summary>
        PartFacts FindPart(uint partId);

        /// <summary>The celestial body with exactly this name; null when there is none.</summary>
        BodyFacts FindBody(string name);

        /// <summary>The game's target; null when it has none.</summary>
        CurrentTargetFacts ReadCurrentTarget();

        /// <summary>Where the game's target is and how it moves; only for a target that <see cref="CurrentTarget.Read"/> gives.</summary>
        TargetStateFacts ReadTargetState();

        /// <summary>
        /// The orbit velocity of the active vessel and of every body on the way up to the root of the system.
        /// </summary>
        IReadOnlyList<Vec> ReadActiveOrbitVelocities();

        double ReadUniversalTime();

        /// <summary>The maneuver nodes of the active vessel in UT order.</summary>
        IReadOnlyList<NodeFacts> ReadNodes();

        CraftFacts ReadActiveCraft();

        /// <summary>
        /// The target vessel, or the vessel of the target docking port; only for such a target that
        /// <see cref="CurrentTarget.Read"/> gives.
        /// </summary>
        CraftFacts ReadTargetCraft();

        /// <summary>
        /// Makes the game recompute the active vessel's flight plan from its orbit now. The game may remove a node whose time
        /// has passed, so nodes read before are read again.
        /// </summary>
        void UpdateFlightPlan();

        /// <summary>Makes what the request names the target, even while an input lock holds target selection.</summary>
        /// <param name="request">Names something that exists and can be targeted.</param>
        void SetTarget(TargetRequest request);

        /// <summary>Removes the target, even while an input lock holds target selection.</summary>
        void ClearTarget();
    }
}
