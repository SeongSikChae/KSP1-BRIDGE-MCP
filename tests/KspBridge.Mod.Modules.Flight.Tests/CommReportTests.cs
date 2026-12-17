using Microsoft.VisualStudio.TestTools.UnitTesting;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Flight.Tests
{
    [TestClass]
    public sealed class CommReportTests
    {
        private static readonly string[] ConnectionKeys = { "connected", "connected_home", "signal_strength", "control_level", "path" };

        private static CommFacts Connected(params CommLinkFacts[] path)
            => new CommFacts(true, new CommConnectionFacts(true, true, 0.5, "FULL", path));

        [TestMethod]
        public void Build_WhenCommNetIsOff_GivesEnabledFalseAndNullForTheRest()
        {
            Dictionary<string, object> comm = CommReport.Build(new CommFacts(false, null));

            Assert.AreEqual(false, comm["enabled"]);
            AssertAllConnectionFieldsNull(comm);
        }

        [TestMethod]
        public void Build_WhenCommNetIsOffEvenWithAConnection_StillGivesNullForTheRest()
        {
            CommFacts facts = new CommFacts(false, new CommConnectionFacts(true, true, 1, "FULL", new CommLinkFacts[0]));

            Dictionary<string, object> comm = CommReport.Build(facts);

            Assert.AreEqual(false, comm["enabled"]);
            AssertAllConnectionFieldsNull(comm);
        }

        [TestMethod]
        public void Build_WhenTheVesselHasNoConnectionObject_GivesEnabledTrueAndNullForTheRest()
        {
            Dictionary<string, object> comm = CommReport.Build(new CommFacts(true, null));

            Assert.AreEqual(true, comm["enabled"]);
            AssertAllConnectionFieldsNull(comm);
        }

        [TestMethod]
        public void Build_WithAConnectionAndNoPath_FillsTheFieldsAndGivesAnEmptyPathNotNull()
        {
            CommFacts facts = new CommFacts(true, new CommConnectionFacts(false, false, 0, "NONE", new CommLinkFacts[0]));

            Dictionary<string, object> comm = CommReport.Build(facts);

            Assert.AreEqual(true, comm["enabled"]);
            Assert.AreEqual(false, comm["connected"]);
            Assert.AreEqual(false, comm["connected_home"]);
            Assert.AreEqual(0.0, comm["signal_strength"]);
            Assert.AreEqual("NONE", comm["control_level"]);
            Assert.IsNotNull(comm["path"]);
            Assert.AreEqual(0, ((List<object>)comm["path"]).Count);
        }

        [TestMethod]
        public void Build_WithThreeLinks_KeepsTheirOrderAndValues()
        {
            CommFacts facts = Connected(
                new CommLinkFacts("Probe", "Relay A", false, 0.9),
                new CommLinkFacts("Relay A", "Relay B", false, 0.8),
                new CommLinkFacts("Relay B", "Kerbin: KSC", true, 0.7));

            Dictionary<string, object> comm = CommReport.Build(facts);

            Assert.AreEqual(true, comm["connected"]);
            Assert.AreEqual(true, comm["connected_home"]);
            Assert.AreEqual(0.5, comm["signal_strength"]);
            Assert.AreEqual("FULL", comm["control_level"]);
            List<object> path = (List<object>)comm["path"];
            Assert.AreEqual(3, path.Count);
            AssertLine(path[0], "Probe", "Relay A", false, 0.9);
            AssertLine(path[1], "Relay A", "Relay B", false, 0.8);
            AssertLine(path[2], "Relay B", "Kerbin: KSC", true, 0.7);
        }

        private static void AssertLine(object line, string from, string to, bool toHome, double signalStrength)
        {
            Dictionary<string, object> l = (Dictionary<string, object>)line;
            CollectionAssert.AreEquivalent(new[] { "from", "to", "to_home", "signal_strength" }, new List<string>(l.Keys));
            Assert.AreEqual(from, l["from"]);
            Assert.AreEqual(to, l["to"]);
            Assert.AreEqual(toHome, l["to_home"]);
            Assert.AreEqual(signalStrength, l["signal_strength"]);
        }

        private static void AssertAllConnectionFieldsNull(Dictionary<string, object> comm)
        {
            CollectionAssert.AreEquivalent(new[] { "enabled", "connected", "connected_home", "signal_strength", "control_level", "path" },
                new List<string>(comm.Keys));
            foreach (string key in ConnectionKeys)
                Assert.IsNull(comm[key], key);
        }
    }
}
