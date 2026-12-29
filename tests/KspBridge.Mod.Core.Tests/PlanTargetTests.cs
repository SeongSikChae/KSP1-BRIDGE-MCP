using Microsoft.VisualStudio.TestTools.UnitTesting;
using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Core.Tests
{
    /// <summary>part_id and start of a submitted plan.</summary>
    [TestClass]
    public sealed class PlanTargetTests
    {
        private readonly FakePlanWorld world = new FakePlanWorld();
        private readonly ProbeStepType probes = new ProbeStepType();
        private EventLog events;
        private Coordinator coordinator;

        [TestInitialize]
        public void Init()
        {
            StepRegistry registry = new StepRegistry();
            registry.Add(probes);
            events = new EventLog(() => 100);
            coordinator = new Coordinator(registry, events, () => 100, world, () => null, () => 1);
            world.MoveParts(world.Active, 1, 2);
        }

        private Dictionary<string, object> Submit(string members, bool replace)
            => coordinator.Submit(Json.ParseObject("{\"steps\":[" + ProbeStepType.Step("a") + "]," + members + "}"), replace);

        private string[] OpenPlans()
            => coordinator.PlanListWithProgress().Cast<Dictionary<string, object>>()
                .Select(p => p["id"] + ":" + p["state"]).ToArray();

        [TestMethod]
        [DataRow("\"part_id\":-1", "part_id")]
        [DataRow("\"part_id\":1.5", "part_id")]
        [DataRow("\"part_id\":\"7\"", "part_id")]
        [DataRow("\"part_id\":true", "part_id")]
        [DataRow("\"part_id\":4294967296", "part_id")]
        [DataRow("\"part_id\":999", "part_id")]
        [DataRow("\"part_id\":1,\"start\":{\"separated_from\":-1}", "start.separated_from")]
        [DataRow("\"part_id\":1,\"start\":{\"separated_from\":1.5}", "start.separated_from")]
        [DataRow("\"part_id\":1,\"start\":{\"separated_from\":\"7\"}", "start.separated_from")]
        [DataRow("\"part_id\":1,\"start\":{\"separated_from\":true}", "start.separated_from")]
        [DataRow("\"part_id\":1,\"start\":{\"separated_from\":4294967296}", "start.separated_from")]
        [DataRow("\"part_id\":1,\"start\":{\"separated_from\":999}", "start.separated_from")]
        [DataRow("\"part_id\":1,\"start\":5", "start")]
        [DataRow("\"part_id\":1,\"start\":[]", "start")]
        [DataRow("\"part_id\":1,\"start\":{}", "start.separated_from")]
        [DataRow("\"part_id\":1,\"start\":{\"separated_from\":2,\"alt\":1}", "start")]
        [DataRow("\"start\":{\"separated_from\":2}", "part_id")]
        [DataRow("\"part_id\":1,\"start\":{\"separated_from\":1}", "start.separated_from")]
        public void BadTarget_IsBadRequest_NamesTheField_AndChangesNothing(string members, string field)
        {
            Submit("\"part_id\":1", replace: false);
            Submit("\"part_id\":2,\"start\":{\"separated_from\":1}", replace: false);
            string[] before = OpenPlans();
            long lastSeq = events.LastSeq;

            foreach (bool replace in new[] { false, true })
            {
                BridgeException ex = Assert.ThrowsExactly<BridgeException>(() => Submit(members, replace));

                Assert.AreEqual("bad_request", ex.Code);
                StringAssert.Contains(ex.Message, field);
                CollectionAssert.AreEqual(before, OpenPlans());
                Assert.AreEqual(lastSeq, events.LastSeq);
            }
        }

        [TestMethod]
        public void BadTarget_IsBadRequest_NamesTheField_AndChangesNothing_ForABusyVessel()
        {
            Submit("\"part_id\":1", replace: false);
            Submit("\"part_id\":2,\"start\":{\"separated_from\":1}", replace: false);
            string[] before = OpenPlans();
            long lastSeq = events.LastSeq;

            BridgeException ex = Assert.ThrowsExactly<BridgeException>(() => Submit("\"part_id\":2", replace: false));

            Assert.AreEqual("bad_request", ex.Code);
            StringAssert.Contains(ex.Message, "plan 1");
            CollectionAssert.AreEqual(before, OpenPlans());
            Assert.AreEqual(lastSeq, events.LastSeq);
        }

        [TestMethod]
        [DataRow("\"part_id\":null,\"start\":null", null)]
        [DataRow("\"part_id\":1,\"start\":null", 1u)]
        [DataRow("\"part_id\":1,\"start\":{\"separated_from\":2,\"alt\":null}", 1u)]
        public void NullMembers_AreAsNotWritten(string members, object partId)
        {
            Dictionary<string, object> answer = Submit(members, replace: false);

            Assert.AreEqual(partId, answer["part_id"]);
        }
    }
}
