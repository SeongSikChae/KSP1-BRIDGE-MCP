using KspBridge.Mod.Core;

namespace KspBridge.Mod.Modules.Docking.Conformance
{
    /// <summary>A game that has the facts of one line and tells whether anything was written to it.</summary>
    internal sealed class FactsApproachWorld : IApproachWorld
    {
        private readonly ApproachTarget target;
        private readonly bool isOnSurface;
        private readonly bool isControllable;
        private readonly bool hasRunningEngine;

        public FactsApproachWorld(ApproachTarget target, bool isOnSurface, bool isControllable, bool hasRunningEngine)
        {
            this.target = target;
            this.isOnSurface = isOnSurface;
            this.isControllable = isControllable;
            this.hasRunningEngine = hasRunningEngine;
        }

        public bool IsWritten { get; private set; }

        public ApproachTarget ReadTarget() => target;

        public bool ReadIsOnSurface() => isOnSurface;

        public bool ReadIsControllable() => isControllable;

        public bool ReadHasRunningEngine() => hasRunningEngine;

        public ApproachMotion ReadMotion() => default;

        public ApproachCraft ReadCraft() => default;

        public void TurnSasOff() => IsWritten = true;

        public void WriteThrottle(double throttle) => IsWritten = true;

        // A registered cut writes the throttle when the failed plan ends.
        public void CutThrottleAtEnd(IPlanScope plan) => IsWritten = true;
    }
}
