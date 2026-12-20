using Microsoft.VisualStudio.TestTools.UnitTesting;
using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Modules.Parts.Tests
{
    [TestClass]
    public sealed class PartReportTests
    {
        private static readonly EventFact[] NoEvents = new EventFact[0];
        private static readonly ResourceFact[] NoResources = new ResourceFact[0];
        private static readonly DeployableFact[] NoDeployables = new DeployableFact[0];
        private static readonly DockingPortFact[] NoPorts = new DockingPortFact[0];
        private static readonly ParachuteFact[] NoParachutes = new ParachuteFact[0];

        private static PartFacts Part(uint id = 1, string name = "fuelTank", string title = "FL-T400 Fuel Tank", EventFact[] events = null,
            ResourceFact[] resources = null, DeployableFact[] deployables = null, DockingPortFact[] ports = null, ParachuteFact[] parachutes = null)
            => new PartFacts(id, name, title, events ?? NoEvents, resources ?? NoResources, deployables ?? NoDeployables, ports ?? NoPorts,
                parachutes ?? NoParachutes);

        private static Dictionary<string, object> Line(PartFacts part) => PartReport.Describe(part);

        private static List<object> List(Dictionary<string, object> line, string key) => (List<object>)line[key];

        private static Dictionary<string, object> Item(List<object> list, int index) => (Dictionary<string, object>)list[index];

        [TestMethod]
        public void PartLine_HasExactlyTheEightKeys()
        {
            CollectionAssert.AreEquivalent(
                new[] { "id", "name", "title", "events", "resources", "deployables", "docking_ports", "parachutes" },
                Line(Part()).Keys.ToArray());
        }

        [TestMethod]
        public void PartLine_CarriesIdNameAndTitle()
        {
            Dictionary<string, object> line = Line(Part(id: 4294967295, name: "solarPanels2", title: "OX-STAT Photovoltaic Panels"));
            Assert.AreEqual(4294967295, line["id"]);
            Assert.AreEqual("solarPanels2", line["name"]);
            Assert.AreEqual("OX-STAT Photovoltaic Panels", line["title"]);
        }

        [TestMethod]
        public void PartWithNothing_HasEmptyLists()
        {
            Dictionary<string, object> line = Line(Part());
            foreach (string key in new[] { "events", "resources", "deployables", "docking_ports", "parachutes" })
                Assert.AreEqual(0, List(line, key).Count, key);
        }

        [TestMethod]
        public void EventLine_KeepsTheTitleSeparateFromTheEventName()
        {
            Dictionary<string, object> line = Line(Part(events: new[] { new EventFact(2, "ModuleDeployableSolarPanel", "Extend", "Extend Panels") }));
            Dictionary<string, object> evt = Item(List(line, "events"), 0);
            CollectionAssert.AreEquivalent(new[] { "module_index", "module", "event", "title" }, evt.Keys.ToArray());
            Assert.AreEqual(2, evt["module_index"]);
            Assert.AreEqual("ModuleDeployableSolarPanel", evt["module"]);
            Assert.AreEqual("Extend", evt["event"]);
            Assert.AreEqual("Extend Panels", evt["title"]);
        }

        [TestMethod]
        public void Events_KeepTheGivenOrder()
        {
            Dictionary<string, object> line = Line(Part(events: new[]
            {
                new EventFact(5, "B", "second", "Second"),
                new EventFact(1, "A", "first", "First"),
                new EventFact(1, "A", "third", "Third"),
            }));
            List<object> events = List(line, "events");
            Assert.AreEqual("second", Item(events, 0)["event"]);
            Assert.AreEqual("first", Item(events, 1)["event"]);
            Assert.AreEqual("third", Item(events, 2)["event"]);
        }

        [TestMethod]
        public void ResourceLine_LockedIsTheOppositeOfFlowState()
        {
            Dictionary<string, object> line = Line(Part(resources: new[]
            {
                new ResourceFact("LiquidFuel", 90.5, 180, flowState: true),
                new ResourceFact("Oxidizer", 0, 220, flowState: false),
            }));
            List<object> resources = List(line, "resources");
            CollectionAssert.AreEquivalent(new[] { "name", "amount", "max", "locked" }, Item(resources, 0).Keys.ToArray());
            Assert.AreEqual("LiquidFuel", Item(resources, 0)["name"]);
            Assert.AreEqual(90.5, Item(resources, 0)["amount"]);
            Assert.AreEqual(180.0, Item(resources, 0)["max"]);
            Assert.AreEqual(false, Item(resources, 0)["locked"]);
            Assert.AreEqual("Oxidizer", Item(resources, 1)["name"]);
            Assert.AreEqual(true, Item(resources, 1)["locked"]);
        }

        [TestMethod]
        public void DeployableLine_HasModuleNumberModuleAndState()
        {
            Dictionary<string, object> line = Line(Part(deployables: new[] { new DeployableFact(3, "ModuleDeployableSolarPanel", "RETRACTED") }));
            Dictionary<string, object> item = Item(List(line, "deployables"), 0);
            CollectionAssert.AreEquivalent(new[] { "module_index", "module", "state" }, item.Keys.ToArray());
            Assert.AreEqual(3, item["module_index"]);
            Assert.AreEqual("ModuleDeployableSolarPanel", item["module"]);
            Assert.AreEqual("RETRACTED", item["state"]);
        }

        [TestMethod]
        public void ParachuteLines_KeepTheGivenOrderAndHaveOnlyModuleNumberStateAndSafety()
        {
            Dictionary<string, object> line = Line(Part(parachutes: new[]
            {
                new ParachuteFact(3, "STOWED", "SAFE"),
                new ParachuteFact(7, "DEPLOYED", "UNSAFE"),
            }));
            List<object> parachutes = List(line, "parachutes");
            Assert.AreEqual(2, parachutes.Count);
            foreach (object item in parachutes)
                CollectionAssert.AreEquivalent(new[] { "module_index", "state", "safety" }, ((Dictionary<string, object>)item).Keys.ToArray());
            Assert.AreEqual(3, Item(parachutes, 0)["module_index"]);
            Assert.AreEqual("STOWED", Item(parachutes, 0)["state"]);
            Assert.AreEqual("SAFE", Item(parachutes, 0)["safety"]);
            Assert.AreEqual(7, Item(parachutes, 1)["module_index"]);
            Assert.AreEqual("DEPLOYED", Item(parachutes, 1)["state"]);
            Assert.AreEqual("UNSAFE", Item(parachutes, 1)["safety"]);
        }

        [TestMethod]
        public void ParachuteLine_GivesEveryStateAndSafetyNameAsTheSameString()
        {
            foreach (string state in ParachuteNamesTests.StateNames())
                foreach (string safety in ParachuteNamesTests.SafetyNames())
                {
                    Dictionary<string, object> item = Item(List(Line(Part(parachutes: new[] { new ParachuteFact(0, state, safety) })), "parachutes"), 0);
                    Assert.AreEqual(state, item["state"]);
                    Assert.AreEqual(safety, item["safety"]);
                }
        }

        [TestMethod]
        public void Build_GivesEachPartOnlyItsOwnParachutes()
        {
            Dictionary<string, object> answer = PartReport.Build(new[]
            {
                Part(id: 1, name: "parachuteLarge", parachutes: new[] { new ParachuteFact(0, "STOWED", "SAFE") }),
                Part(id: 2),
            });
            List<object> parts = (List<object>)answer["parts"];
            Assert.AreEqual(1, List((Dictionary<string, object>)parts[0], "parachutes").Count);
            Assert.AreEqual(0, List((Dictionary<string, object>)parts[1], "parachutes").Count);
        }

        [TestMethod]
        public void Build_WritesAPartWithoutParachutesAsAnEmptyJsonArray()
        {
            string json = KspBridge.Mod.Core.Json.Write(PartReport.Build(new[] { Part(id: 5) }));
            StringAssert.Contains(json, "\"parachutes\":[]");
        }

        [TestMethod]
        public void DockingPortLine_HasModuleNumberStateAndPartner()
        {
            Dictionary<string, object> item = Item(List(Line(Part(ports: new[] { new DockingPortFact(1, "Ready", null) })), "docking_ports"), 0);
            CollectionAssert.AreEquivalent(new[] { "module_index", "state", "docked_part_id" }, item.Keys.ToArray());
            Assert.AreEqual(1, item["module_index"]);
            Assert.AreEqual("Ready", item["state"]);
        }

        [TestMethod]
        [DataRow("Docked (dockee)")]
        [DataRow("Docked (docker)")]
        [DataRow("Docked (same vessel)")]
        [DataRow("PreAttached")]
        public void CoupledState_WithAPartnerPort_GivesThePartnerPartId(string state)
        {
            Assert.AreEqual(77u, DockedPartId(state, 77u));
        }

        [TestMethod]
        [DataRow("Docked (dockee)")]
        [DataRow("Docked (docker)")]
        [DataRow("Docked (same vessel)")]
        [DataRow("PreAttached")]
        public void CoupledState_WithoutAPartnerPort_GivesNull(string state)
        {
            Assert.IsNull(DockedPartId(state, null));
        }

        [TestMethod]
        [DataRow("Ready")]
        [DataRow("Acquire")]
        [DataRow("Acquire (dockee)")]
        [DataRow("Disengage")]
        [DataRow("Disabled")]
        public void OtherState_GivesNullEvenWithAPartnerPort(string state)
        {
            Assert.IsNull(DockedPartId(state, 77u));
        }

        [TestMethod]
        public void Build_KeepsTheGivenPartOrderAndGivesDistinctIds()
        {
            Dictionary<string, object> answer = PartReport.Build(new[] { Part(id: 30), Part(id: 10), Part(id: 20) });
            List<object> parts = (List<object>)answer["parts"];
            CollectionAssert.AreEqual(new object[] { 30u, 10u, 20u }, parts.Select(p => ((Dictionary<string, object>)p)["id"]).ToArray());
            Assert.AreEqual(parts.Count, parts.Select(p => ((Dictionary<string, object>)p)["id"]).Distinct().Count());
        }

        [TestMethod]
        public void Build_WithNoParts_GivesAnEmptyArray()
        {
            Dictionary<string, object> answer = PartReport.Build(new PartFacts[0]);
            CollectionAssert.AreEquivalent(new[] { "parts" }, answer.Keys.ToArray());
            Assert.AreEqual(0, ((List<object>)answer["parts"]).Count);
        }

        [TestMethod]
        public void Build_WritesAsJsonWithWholeNumberIds()
        {
            string json = KspBridge.Mod.Core.Json.Write(PartReport.Build(new[]
            {
                Part(id: 4294967295, events: new[] { new EventFact(0, "ModuleX", "Go", "Go now") },
                    ports: new[] { new DockingPortFact(1, "PreAttached", 7u), new DockingPortFact(2, "Ready", null) }),
            }));
            StringAssert.Contains(json, "\"id\":4294967295");
            StringAssert.Contains(json, "\"docked_part_id\":7");
            StringAssert.Contains(json, "\"docked_part_id\":null");
            StringAssert.Contains(json, "\"title\":\"Go now\"");
        }

        private static object DockedPartId(string state, uint? partner)
        {
            Dictionary<string, object> line = Line(Part(ports: new[] { new DockingPortFact(0, state, partner) }));
            return Item(List(line, "docking_ports"), 0)["docked_part_id"];
        }
    }
}
