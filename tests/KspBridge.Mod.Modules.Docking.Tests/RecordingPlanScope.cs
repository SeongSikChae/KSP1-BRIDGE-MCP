using KspBridge.Mod.Core;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Docking.Tests
{
    /// <summary>The plan a step starts in: records the released holds; a start puts nothing else in the plan.</summary>
    internal sealed class RecordingPlanScope : IPlanScope
    {
        public readonly List<string> Released = new List<string>();

        public Vessel Vessel => null;

        public bool OtherVesselPlanRunning => false;

        public IPlanHold Hold => null;

        public void SetHold(IPlanHold hold, string reason) => Assert.Fail("no hold at the start");

        public bool ReleaseHold(string reason)
        {
            Released.Add(reason);
            return false;
        }

        public void AtEnd(string key, Action<string> action) => Assert.Fail("nothing to do at the end of the plan");
    }
}
