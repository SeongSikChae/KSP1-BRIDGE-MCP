using KspBridge.Mod.Core;
using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Warp
{
    /// <summary>
    /// Never ends a plan. It only tells set_time_warp when a plan starts, so a rate it left waiting for the LateUpdate is dropped and
    /// does not reach into the plan.
    /// </summary>
    internal sealed class FreeWarpPlanStartGuard : IPlanGuard
    {
        private static readonly GuardOption[] NoOptions = new GuardOption[0];

        private readonly Action dropPending;

        public FreeWarpPlanStartGuard(Action dropPending) => this.dropPending = dropPending;

        public IReadOnlyList<GuardOption> Options => NoOptions;

        public int Priority => int.MaxValue;

        public void Start(int planId) => dropPending();

        public GuardTrip Check(Func<string, bool> enabled) => null;

        public void Stop()
        {
        }
    }
}
