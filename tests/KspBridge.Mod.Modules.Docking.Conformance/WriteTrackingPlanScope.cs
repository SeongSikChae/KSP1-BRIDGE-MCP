using KspBridge.Mod.Core;
using System;

namespace KspBridge.Mod.Modules.Docking.Conformance
{
    /// <summary>A plan with no hold that only tells whether anything was done to it.</summary>
    internal sealed class WriteTrackingPlanScope : IPlanScope
    {
        public bool IsWritten { get; private set; }

        public Vessel Vessel => null;

        public bool OtherVesselPlanRunning => false;

        public IPlanHold Hold => null;

        public void SetHold(IPlanHold hold, string reason) => IsWritten = true;

        public bool ReleaseHold(string reason)
        {
            IsWritten = true;
            return false;
        }

        public void AtEnd(string key, Action<string> action) => IsWritten = true;
    }
}
