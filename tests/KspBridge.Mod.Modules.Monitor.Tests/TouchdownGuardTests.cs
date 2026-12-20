using KspBridge.Mod.Core;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Modules.Monitor.Tests
{
    [TestClass]
    public sealed class TouchdownGuardTests
    {
        private EventLog log;
        private TouchdownFrame frame;
        private TouchdownGuard guard;

        [TestInitialize]
        public void Init()
        {
            log = new EventLog(() => 100);
            guard = new TouchdownGuard(log, () => frame);
        }

        private static TouchdownFrame Frame(string situation, double longitude = 12.5)
            => new TouchdownFrame(situation, "Kerbin", -0.25, longitude, 6.5, -6.4);

        private GuardTrip Check(TouchdownFrame next)
        {
            frame = next;
            return guard.Check(key => true);
        }

        private List<Dictionary<string, object>> Touchdowns()
            => log.Since(0, 1000).Where(e => (string)e["type"] == "touchdown").ToList();

        private static Dictionary<string, object> Data(Dictionary<string, object> evt) => (Dictionary<string, object>)evt["data"];

        [TestMethod]
        public void Options_AndPriority()
        {
            Assert.AreEqual(0, guard.Options.Count);
            Assert.AreEqual(0, guard.Priority);
        }

        [TestMethod]
        [DataRow("LANDED")]
        [DataRow("SPLASHED")]
        public void Touchdown_HasTheSixKeys_AndThePlanId(string grounded)
        {
            guard.Start(7);
            Check(Frame("FLYING"));
            Check(Frame(grounded));

            List<Dictionary<string, object>> recorded = Touchdowns();
            Assert.AreEqual(1, recorded.Count);
            Assert.AreEqual(7, recorded[0]["plan_id"]);
            CollectionAssert.AreEquivalent(
                new[] { "situation", "body", "latitude_deg", "longitude_deg", "surface_mps", "vertical_mps" },
                Data(recorded[0]).Keys.ToArray());
            Assert.AreEqual(grounded, Data(recorded[0])["situation"]);
        }

        [TestMethod]
        public void Touchdown_CarriesTheFrameValues_AndFoldsTheLongitude()
        {
            guard.Start(7);
            Check(Frame("FLYING"));
            Check(Frame("LANDED", longitude: 190));

            Dictionary<string, object> data = Data(Touchdowns().Single());
            Assert.AreEqual("LANDED", data["situation"]);
            Assert.AreEqual("Kerbin", data["body"]);
            Assert.AreEqual(-0.25, (double)data["latitude_deg"]);
            Assert.AreEqual(-170.0, (double)data["longitude_deg"]);
            Assert.AreEqual(6.5, (double)data["surface_mps"]);
            Assert.AreEqual(-6.4, (double)data["vertical_mps"]);
        }

        [TestMethod]
        public void Check_NeverTrips_EvenOnTheFrameItRecords()
        {
            guard.Start(7);

            Assert.IsNull(Check(Frame("FLYING")));
            Assert.IsNull(Check(Frame("LANDED")));
            Assert.AreEqual(1, Touchdowns().Count);
            Assert.IsNull(Check(Frame("LANDED")));
        }

        [TestMethod]
        [DataRow("FLYING", "LANDED")]
        [DataRow("SUB_ORBITAL", "SPLASHED")]
        public void ANewPlan_RecordsItsOwnTouchdown_AfterThePlanBeforeEndedOnAnySituation(string before, string after)
        {
            guard.Start(7);
            Check(Frame("FLYING"));
            Check(Frame("LANDED"));
            guard.Stop();
            guard.Start(8);
            Check(Frame(before));
            Check(Frame(after));

            List<Dictionary<string, object>> recorded = Touchdowns();
            Assert.AreEqual(2, recorded.Count);
            Assert.AreEqual(7, recorded[0]["plan_id"]);
            Assert.AreEqual(8, recorded[1]["plan_id"]);
        }

        [TestMethod]
        public void ANewPlan_AfterThePlanBeforeEndedInTheAir_RecordsItsOwnTouchdown()
        {
            guard.Start(7);
            Check(Frame("FLYING"));
            guard.Stop();
            guard.Start(8);
            Check(Frame("FLYING"));
            Check(Frame("SPLASHED"));

            Dictionary<string, object> only = Touchdowns().Single();
            Assert.AreEqual(8, only["plan_id"]);
        }

        [TestMethod]
        public void ANewPlan_WhoseFirstFrameIsGrounded_RecordsNothing_EvenAfterAnAirborneEnd()
        {
            guard.Start(7);
            Check(Frame("FLYING"));
            guard.Stop();
            guard.Start(8);
            Check(Frame("LANDED"));

            Assert.AreEqual(0, Touchdowns().Count);
        }

        [TestMethod]
        public void AFrameWithoutAnActiveVessel_IsNotJudged_ButTheNextOneCountsAsTheTouchdownFrame()
        {
            guard.Start(7);
            Check(Frame("FLYING"));
            Assert.IsNull(Check(null));
            Assert.AreEqual(0, Touchdowns().Count);
            Check(Frame("LANDED"));

            Assert.AreEqual(1, Touchdowns().Count);
        }

        [TestMethod]
        public void TheSameFrameChecked_Twice_RecordsOnce()
        {
            guard.Start(7);
            Check(Frame("FLYING"));
            Check(Frame("LANDED"));
            Check(Frame("LANDED"));

            Assert.AreEqual(1, Touchdowns().Count);
        }

        [TestMethod]
        public void NothingIsRecorded_WhileTheSituationStaysAirborne_OrBeforeAnyPlanFrame()
        {
            guard.Start(7);
            Check(Frame("FLYING"));
            Check(Frame("SUB_ORBITAL"));
            Check(Frame("ORBITING"));

            Assert.AreEqual(0, log.Since(0, 1000).Count);
        }
    }
}
