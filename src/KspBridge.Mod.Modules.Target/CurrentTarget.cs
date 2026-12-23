namespace KspBridge.Mod.Modules.Target
{
    /// <summary>The target of the active vessel as the tools see it.</summary>
    internal static class CurrentTarget
    {
        /// <summary>
        /// Null when the game has no target, when the target object is destroyed, or when it meets a condition on which the game
        /// drops a target by itself, whether the game has done so yet or not. Also null for a kind of target that is neither a
        /// vessel, a docking port nor a celestial body.
        /// </summary>
        public static TargetIdentity Read(ITargetWorld world)
        {
            CurrentTargetFacts facts = world.ReadCurrentTarget();
            if (facts == null || facts.IsDestroyed)
                return null;

            bool isDropped = facts.SharesMainBodyOrbitDriver
                || facts.IsBodyAboveMainBody
                || !facts.HasTransform
                || (!facts.IsActiveTargetable && facts.IsOfActiveVessel);
            return isDropped ? null : facts.Identity;
        }
    }
}
