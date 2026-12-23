namespace KspBridge.Mod.Modules.Docking.Conformance
{
    /// <summary>
    /// R03-R1: starts the step approach on the facts of each line. The line format is in <c>lean/Oracles/R03R1.lean</c>.
    /// </summary>
    internal sealed class ApproachStartAdapter : ILineAdapter
    {
        private const int TargetWord = 3;

        public string Answer(string[] words)
        {
            if (words.Length <= TargetWord
                || !LineWords.TryBool(words[0], out bool isOnSurface)
                || !LineWords.TryBool(words[1], out bool isUncontrollable)
                || !LineWords.TryBool(words[2], out bool hasRunningEngine)
                || !TryTarget(words, out ApproachTarget target))
                return null;

            FactsApproachWorld world = new FactsApproachWorld(target, isOnSurface, !isUncontrollable, hasRunningEngine);
            WriteTrackingPlanScope plan = new WriteTrackingPlanScope();
            return LineWords.Outcome(() => ApproachStart.Run(world, plan), () => world.IsWritten || plan.IsWritten);
        }

        private static bool TryTarget(string[] words, out ApproachTarget target)
        {
            target = null;
            int count = words.Length - TargetWord;
            switch (words[TargetWord])
            {
                case "none":
                    return count == 1;
                case "body":
                    target = ApproachTarget.Body();
                    return count == 1;
                case "craft":
                    if (count != 4
                        || !LineWords.TryBool(words[TargetWord + 1], out bool isLoaded)
                        || !LineWords.TryBool(words[TargetWord + 2], out bool isAtSameBody)
                        || !LineWords.TryBool(words[TargetWord + 3], out bool isOnSurface))
                        return false;
                    target = ApproachTarget.Craft(new object(), isLoaded, isAtSameBody, isOnSurface);
                    return true;
                default:
                    return false;
            }
        }
    }
}
