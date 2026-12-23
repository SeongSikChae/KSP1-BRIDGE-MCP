using KspBridge.Mod.Core;
using System;

namespace KspBridge.Mod.Modules.Docking
{
    /// <summary>The start of the step approach: the conditions that fail it (R03-R1) and what it changes when it starts.</summary>
    internal static class ApproachStart
    {
        /// <summary>
        /// The target the step starts with. When the step cannot start, nothing has been written and the exception says why.
        /// </summary>
        public static ApproachTarget Run(IApproachWorld world, IPlanScope plan)
        {
            ApproachTarget target = world.ReadTarget();
            string failure = Failure(world, target);
            if (failure != null)
                throw new InvalidOperationException(failure);

            world.TurnSasOff();
            plan.ReleaseHold(ApproachStepType.TypeName);
            world.CutThrottleAtEnd(plan);
            return target;
        }

        private static string Failure(IApproachWorld world, ApproachTarget target)
        {
            if (target == null)
                return "there is no target (set one with set_target)";
            if (target.IsBody)
                return "the target is a celestial body, not a vessel or a docking port";
            if (!target.IsLoaded)
                return "the target vessel is not loaded";
            if (!target.IsAtSameBody)
                return "the target vessel orbits another body";
            if (world.ReadIsOnSurface())
                return "the vessel is landed, splashed or on the pad";
            if (target.IsOnSurface)
                return "the target vessel is landed, splashed or on the pad";
            if (!world.ReadIsControllable())
                return "the vessel is not controllable";
            if (!world.ReadHasRunningEngine())
                return "no engine is running";
            return null;
        }
    }
}
