namespace KspBridge.Mod.Modules.Monitor
{
    /// <summary>
    /// Decides on which judging frame of a plan the touchdown is recorded: the first frame whose situation is a grounded one
    /// right after a frame whose situation is an airborne one. The first frame of a plan has no frame before it, so it never counts.
    /// </summary>
    internal sealed class TouchdownRule
    {
        private bool hasPrevious;
        private bool previousAirborne;
        private bool recorded;

        public static bool IsAirborne(string situation)
            => situation == "FLYING" || situation == "SUB_ORBITAL" || situation == "ORBITING" || situation == "ESCAPING";

        public static bool IsGrounded(string situation) => situation == "LANDED" || situation == "SPLASHED";

        /// <summary>True when the frame with this situation is the one to record. Judging the same frame twice records it once.</summary>
        public bool Judge(string situation)
        {
            bool record = !recorded && hasPrevious && previousAirborne && IsGrounded(situation);
            recorded |= record;
            hasPrevious = true;
            previousAirborne = IsAirborne(situation);
            return record;
        }

        /// <summary>Forgets the frame before and that a touchdown was recorded: the next frame is the first of a new plan.</summary>
        public void Reset()
        {
            hasPrevious = false;
            previousAirborne = false;
            recorded = false;
        }
    }
}
