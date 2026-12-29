using KspBridge.Mod.Core;
using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Condition
{
    /// <summary>
    /// Ends one plan with no_thrust when the plan asked for it: off by default, because a stage that burns out is normal in a plan
    /// that stages afterwards (D002).
    /// </summary>
    internal sealed class NoThrustGuard : IPlanGuard
    {
        internal static readonly IReadOnlyList<GuardOption> Keys = new[] { new GuardOption(EndReasons.NoThrust, false) };

        private readonly Func<Vessel> vessel;
        private readonly Func<Vessel, EngineState?> read;

        /// <param name="vessel">The plan's vessel; a null reference when it has none.</param>
        /// <param name="read">Null when the vessel cannot be read.</param>
        public NoThrustGuard(Func<Vessel> vessel, Func<Vessel, EngineState?> read)
        {
            this.vessel = vessel;
            this.read = read;
        }

        public IReadOnlyList<GuardOption> Options => Keys;

        public int Priority => 1;

        public void Start(int planId)
        {
        }

        public GuardTrip Check(Func<string, bool> enabled)
        {
            Vessel own = enabled(EndReasons.NoThrust) ? vessel() : null;
            if (ReferenceEquals(own, null) || !(read(own) is EngineState state) || !NoThrustRule.Judge(state))
                return null;
            return new GuardTrip(EndReasons.NoThrust,
                "throttle is up but every engine is out (" + state.FlamedOut + " flamed out, none running)");
        }

        public void Stop()
        {
        }
    }
}
