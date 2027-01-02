using Microsoft.VisualStudio.TestTools.UnitTesting;
using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Core.Tests
{
    /// <summary>A module's step type that thrusts, in a plan the real Coordinator runs.</summary>
    internal static class ThrustStepCheck
    {
        /// <summary>A plan submitted during rails time warp fails on the step's first frame.</summary>
        public static void FailsInRailsWarp(IStepType type, string parameters)
        {
            IStepRun run = type.Create(Json.ParseObject(parameters));
            Assert.IsTrue(run is IThrustStep);
            Assert.IsFalse(run is IPhysicsStep);

            FakePlanWorld world = new FakePlanWorld { RailsWarp = true };
            StepRegistry registry = new StepRegistry();
            registry.Add(type);
            EventLog events = new EventLog(() => 0);
            Coordinator coordinator = new Coordinator(registry, events, () => 0, world, () => null, () => 1);
            coordinator.Submit(Json.ParseObject("{\"steps\":[{\"type\":\"" + type.Name + "\",\"params\":" + parameters + "}]}"),
                replace: false);

            coordinator.FixedUpdate();

            Dictionary<string, object> data =
                (Dictionary<string, object>)events.Since(0, 1000).Single(e => (string)e["type"] == "plan_aborted")["data"];
            Assert.AreEqual(EndReasons.StepFailed, data["end_reason"]);
            StringAssert.Contains((string)data["detail"], "rails time warp");
            StringAssert.Contains((string)data["detail"], "set_time_warp");
        }
    }
}
