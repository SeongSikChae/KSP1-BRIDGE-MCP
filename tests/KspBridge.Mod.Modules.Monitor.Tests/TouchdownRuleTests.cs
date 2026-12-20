using Microsoft.VisualStudio.TestTools.UnitTesting;
using System.Linq;

namespace KspBridge.Mod.Modules.Monitor.Tests
{
    [TestClass]
    public sealed class TouchdownRuleTests
    {
        private static readonly string[] Airborne = { "FLYING", "SUB_ORBITAL", "ORBITING", "ESCAPING" };
        private static readonly string[] Grounded = { "LANDED", "SPLASHED" };

        /// <summary>Judges one frame per name and writes 1 where the frame is recorded, 0 where it is not.</summary>
        private static string Judge(TouchdownRule rule, params string[] situations)
            => string.Concat(situations.Select(s => rule.Judge(s) ? "1" : "0"));

        private static string Judge(params string[] situations) => Judge(new TouchdownRule(), situations);

        [TestMethod]
        public void EveryAirborneThenGroundedPair_IsRecordedOnTheSecondFrameOnly()
        {
            foreach (string air in Airborne)
            {
                foreach (string ground in Grounded)
                    Assert.AreEqual("01", Judge(air, ground), air + " -> " + ground);
            }
        }

        [TestMethod]
        public void SituationNamesOutsideBothSets_AreNeitherAirborneNorGrounded()
        {
            foreach (string name in new[] { "PRELAUNCH", "DOCKED", "X", "", null })
            {
                Assert.IsFalse(TouchdownRule.IsAirborne(name), name);
                Assert.IsFalse(TouchdownRule.IsGrounded(name), name);
            }
        }

        [TestMethod]
        public void FirstFrameGrounded_IsNotRecorded_ButTheNextTouchdownIs()
        {
            Assert.AreEqual("0", Judge("LANDED"));
            Assert.AreEqual("0", Judge("SPLASHED"));
            Assert.AreEqual("0001", Judge("LANDED", "FLYING", "FLYING", "LANDED"));
            Assert.AreEqual("001", Judge("LANDED", "FLYING", "LANDED"));
        }

        [TestMethod]
        [DataRow("PRELAUNCH", "LANDED")]
        [DataRow("PRELAUNCH", "SPLASHED")]
        [DataRow("DOCKED", "LANDED")]
        [DataRow("DOCKED", "SPLASHED")]
        [DataRow("X", "LANDED")]
        public void FromANonAirborneSituation_GroundedIsNotRecorded(string before, string after)
        {
            Assert.AreEqual("00", Judge(before, after));
        }

        [TestMethod]
        public void FromPrelaunchThroughFlying_LandingIsRecorded()
        {
            Assert.AreEqual("001", Judge("PRELAUNCH", "FLYING", "LANDED"));
            Assert.AreEqual("0001", Judge("PRELAUNCH", "PRELAUNCH", "FLYING", "SPLASHED"));
        }

        [TestMethod]
        public void AfterTheFirstRecord_LaterTouchdownsAreNot()
        {
            Assert.AreEqual("0100", Judge("FLYING", "LANDED", "FLYING", "SPLASHED"));
            Assert.AreEqual("010", Judge("FLYING", "LANDED", "SPLASHED"));
            Assert.AreEqual("01000", Judge("ORBITING", "SPLASHED", "SUB_ORBITAL", "ESCAPING", "LANDED"));
        }

        [TestMethod]
        public void Reset_ForgetsTheFrameBeforeAndThatARecordWasMade()
        {
            TouchdownRule rule = new TouchdownRule();
            Assert.AreEqual("01", Judge(rule, "FLYING", "LANDED"));
            rule.Reset();
            Assert.AreEqual("0", Judge(rule, "LANDED"));

            rule = new TouchdownRule();
            Judge(rule, "FLYING", "LANDED");
            rule.Reset();
            Assert.AreEqual("01", Judge(rule, "FLYING", "SPLASHED"));
        }

        [TestMethod]
        public void ResetBeforeTheFirstJudge_ChangesNothing()
        {
            TouchdownRule rule = new TouchdownRule();
            rule.Reset();
            Assert.AreEqual("01", Judge(rule, "FLYING", "LANDED"));
        }

        [TestMethod]
        public void TheSameFrameJudgedTwice_IsRecordedOnce()
        {
            TouchdownRule rule = new TouchdownRule();
            Assert.IsFalse(rule.Judge("FLYING"));
            Assert.IsTrue(rule.Judge("LANDED"));
            Assert.IsFalse(rule.Judge("LANDED"));
        }

        [TestMethod]
        public void AnUnknownNameBetween_BreaksTheAirborneFrameBefore()
        {
            Assert.AreEqual("000", Judge("FLYING", "X", "LANDED"));
            Assert.AreEqual("000", Judge("FLYING", "DOCKED", "LANDED"));
        }

        // The same answers as lean/Touchdown.lean `model` gives for these situation lists.
        [TestMethod]
        [DataRow("", "")]
        [DataRow("FLYING", "0")]
        [DataRow("FLYING,LANDED", "01")]
        [DataRow("LANDED,FLYING,SPLASHED", "001")]
        [DataRow("PRELAUNCH,FLYING,LANDED", "001")]
        [DataRow("FLYING,LANDED,FLYING,SPLASHED", "0100")]
        [DataRow("ORBITING,DOCKED,LANDED,ESCAPING,SPLASHED", "00001")]
        [DataRow("SUB_ORBITAL,SUB_ORBITAL,SPLASHED,LANDED", "0010")]
        [DataRow("ESCAPING,PRELAUNCH,SPLASHED", "000")]
        [DataRow("LANDED,SPLASHED,PRELAUNCH,DOCKED,LANDED", "00000")]
        public void MatchesTheFormalModel(string situations, string expected)
        {
            string[] frames = situations.Length == 0 ? new string[0] : situations.Split(',');
            Assert.AreEqual(expected, Judge(frames));
        }
    }
}
