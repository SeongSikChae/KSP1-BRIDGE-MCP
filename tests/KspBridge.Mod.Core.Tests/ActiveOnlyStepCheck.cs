using Microsoft.VisualStudio.TestTools.UnitTesting;
using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Core.Tests
{
    /// <summary>A module's step type that works only on the active vessel, in a plan the real Coordinator runs.</summary>
    internal static class ActiveOnlyStepCheck
    {
        /// <summary>
        /// The plan of another vessel fails on the step's first frame. Had Begin been called, the message would be the step's own.
        /// </summary>
        public static void FailsOnAnotherVessel(IStepType type, string parameters)
        {
            Assert.IsTrue(type.Create(Json.ParseObject(parameters)) is IActiveVesselStep step && step.RequiresActiveVessel);

            FakePlanWorld world = new FakePlanWorld();
            world.AddVessel("other", 10);
            StepRegistry registry = new StepRegistry();
            registry.Add(type);
            EventLog events = new EventLog(() => 0);
            Coordinator coordinator = new Coordinator(registry, events, () => 0, world, () => null, () => 1);
            coordinator.Submit(Json.ParseObject("{\"part_id\":10,\"steps\":[{\"type\":\"" + type.Name + "\",\"params\":"
                + parameters + "}]}"), replace: false);

            coordinator.FixedUpdate();

            Dictionary<string, object> data =
                (Dictionary<string, object>)events.Since(0, 1000).Single(e => (string)e["type"] == "plan_aborted")["data"];
            Assert.AreEqual(EndReasons.StepFailed, data["end_reason"]);
            StringAssert.Contains((string)data["detail"], "not the active vessel");
        }
    }
}
