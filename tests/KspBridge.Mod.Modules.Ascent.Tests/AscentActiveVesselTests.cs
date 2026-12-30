using KspBridge.Mod.Core;
using KspBridge.Mod.Core.Tests;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Modules.Ascent.Tests
{
    [TestClass]
    public sealed class AscentActiveVesselTests
    {
        [TestMethod]
        [DataRow(AscendStepType.TypeName, "{\"apoapsis_m\":80000}")]
        [DataRow(CircularizeStepType.TypeName, "{}")]
        public void AscentSteps_OnAnotherVessel_AreNotRefused(string type, string parameters)
        {
            EventLog events = new EventLog(() => 0);
            IStepType stepType = type == AscendStepType.TypeName
                ? new AscendStepType(events)
                : (IStepType)new CircularizeStepType(events);
            Assert.IsFalse(stepType.Create(Json.ParseObject(parameters)) is IActiveVesselStep);

            FakePlanWorld world = new FakePlanWorld();
            world.AddVessel("other", 10);
            StepRegistry registry = new StepRegistry();
            registry.Add(stepType);
            Coordinator coordinator = new Coordinator(registry, events, () => 0, world, () => null, () => 1);
            coordinator.Submit(Json.ParseObject("{\"part_id\":10,\"steps\":[{\"type\":\"" + type + "\",\"params\":"
                + parameters + "}]}"), replace: false);

            coordinator.FixedUpdate();

            Dictionary<string, object> data =
                (Dictionary<string, object>)events.Since(0, 1000).Single(e => (string)e["type"] == "plan_aborted")["data"];
            Assert.AreEqual(EndReasons.StepFailed, data["end_reason"]);
            string detail = (string)data["detail"];
            Assert.IsFalse(detail.Contains("not the active vessel"), detail);
            StringAssert.Contains(detail, "there is no vessel for this plan");
        }
    }
}
