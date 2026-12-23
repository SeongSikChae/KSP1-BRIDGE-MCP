using KspBridge.Mod.Core;
using KspBridge.Mod.Modules.Flight;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System;
using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Modules.Target.Tests
{
    [TestClass]
    public sealed class TargetCommandsTests
    {
        private const uint OtherVessel = 2;
        private const uint ActiveVessel = 1;
        private const uint Part = 10;
        private const uint ActivePart = 11;
        private const uint UnloadedPart = 12;

        private static readonly string[] AnswerFields =
        {
            "target", "distance_m", "relative_speed_mps", "closing_speed_mps", "port", "closest", "closest_unavailable",
        };

        private static readonly string[] RejectionPhrases =
        {
            "does not exist", "active vessel", "not loaded", "not a docking port", "too far", "cannot be targeted",
        };

        /// <summary>
        /// The active vessel orbits Mun. Part 10 of another vessel has docking ports as modules 1 and 3, 150 m and 160 m from the
        /// active vessel.
        /// </summary>
        private static FakeWorld World()
        {
            FakeWorld world = new FakeWorld();
            world.Vessels[ActiveVessel] = true;
            world.Vessels[OtherVessel] = false;
            world.Parts[Part] = PartFacts.Loaded(false, new[] { PortAt(1, 150), PortAt(3, 160) });
            world.Parts[ActivePart] = PartFacts.Loaded(true, new[] { PortAt(0, 1) });
            world.Parts[UnloadedPart] = PartFacts.NotLoaded();
            world.Bodies["Sun"] = new BodyFacts(isMainBody: false, hasOrbit: false, isAboveMainBody: true);
            world.Bodies["Kerbin"] = new BodyFacts(isMainBody: false, hasOrbit: true, isAboveMainBody: true);
            world.Bodies["Mun"] = new BodyFacts(isMainBody: true, hasOrbit: true, isAboveMainBody: false);
            world.Bodies["Duna"] = new BodyFacts(isMainBody: false, hasOrbit: true, isAboveMainBody: false);
            return world;
        }

        private static PortPose PortAt(int moduleIndex, double x)
            => new PortPose(moduleIndex, new Pose(new Vec(x, 0, 0), new Vec(1, 0, 0)));

        private static Dictionary<string, object> Set(FakeWorld world, string json, bool isPlanRunning = false)
            => new TargetCommands(world, isPlanRunning).Set(Json.ParseObject(json));

        private static Dictionary<string, object> TargetOf(Dictionary<string, object> answer)
        {
            CollectionAssert.AreEquivalent(AnswerFields, answer.Keys.ToArray());
            return (Dictionary<string, object>)answer["target"];
        }

        private static void AssertTarget(Dictionary<string, object> target, string kind, uint? vesselId, uint? partId,
            int? moduleIndex, string body, string name)
        {
            CollectionAssert.AreEquivalent(
                new[] { "kind", "vessel_id", "part_id", "module_index", "body", "name" }, target.Keys.ToArray());
            Assert.AreEqual(kind, target["kind"]);
            Assert.AreEqual(vesselId, (uint?)target["vessel_id"]);
            Assert.AreEqual(partId, (uint?)target["part_id"]);
            Assert.AreEqual(moduleIndex, (int?)target["module_index"]);
            Assert.AreEqual(body, target["body"]);
            Assert.AreEqual(name, target["name"]);
        }

        private static void AssertRejected(FakeWorld world, Action call, string phrase)
        {
            BridgeException error = Assert.ThrowsExactly<BridgeException>(call);

            Assert.AreEqual("bad_request", error.Code);
            CollectionAssert.AreEqual(new[] { phrase }, RejectionPhrases.Where(error.Message.Contains).ToArray(), error.Message);
            Assert.IsEmpty(world.TargetChanges);
        }

        [TestMethod]
        public void SetVessel_SetsItAndAnswersIt()
        {
            FakeWorld world = World();

            Dictionary<string, object> answer = Set(world, "{\"vessel_id\":2}");

            Assert.AreEqual(OtherVessel, ((TargetRequest.ForVessel)world.TargetChanges.Single()).VesselId);
            AssertTarget(TargetOf(answer), "vessel", OtherVessel, null, null, null, "Craft 2");
        }

        [TestMethod]
        [DataRow(1)]
        [DataRow(3)]
        public void SetPort_SetsTheModuleOfTheGivenNumber(int moduleIndex)
        {
            FakeWorld world = World();

            Dictionary<string, object> answer = Set(world, "{\"part_id\":10,\"module_index\":" + moduleIndex + "}");

            TargetRequest.ForPort request = (TargetRequest.ForPort)world.TargetChanges.Single();
            Assert.AreEqual(Part, request.PartId);
            Assert.AreEqual(moduleIndex, request.ModuleIndex);
            AssertTarget(TargetOf(answer), "port", 100, Part, moduleIndex, null, "Craft 100");
        }

        [TestMethod]
        [DataRow("Duna")]
        [DataRow("Sun")]
        public void SetBody_SetsItAndAnswersIt(string name)
        {
            FakeWorld world = World();

            Dictionary<string, object> answer = Set(world, "{\"body\":\"" + name + "\"}");

            Assert.AreEqual(name, ((TargetRequest.ForBody)world.TargetChanges.Single()).Name);
            AssertTarget(TargetOf(answer), "body", null, null, null, name, name);
        }

        [TestMethod]
        [DataRow("{\"vessel_id\":99}", "does not exist")]
        [DataRow("{\"part_id\":99,\"module_index\":1}", "does not exist")]
        [DataRow("{\"body\":\"Nowhere\"}", "does not exist")]
        [DataRow("{\"body\":\"mun\"}", "does not exist")]
        [DataRow("{\"body\":\"too far\"}", "does not exist")]
        [DataRow("{\"vessel_id\":1}", "active vessel")]
        [DataRow("{\"part_id\":11,\"module_index\":0}", "active vessel")]
        [DataRow("{\"part_id\":12,\"module_index\":0}", "not loaded")]
        [DataRow("{\"part_id\":10,\"module_index\":0}", "not a docking port")]
        [DataRow("{\"part_id\":10,\"module_index\":3000000000}", "not a docking port")]
        [DataRow("{\"body\":\"Mun\"}", "cannot be targeted")]
        [DataRow("{\"body\":\"Kerbin\"}", "cannot be targeted")]
        public void TargetThatCannotBeSet_IsRejectedWithItsReason(string json, string phrase)
        {
            FakeWorld world = World();

            AssertRejected(world, () => Set(world, json), phrase);
        }

        [TestMethod]
        public void PortAt200Metres_IsSet()
        {
            FakeWorld world = World();
            world.ActivePosition = new Vec(-50, 0, 0);

            Set(world, "{\"part_id\":10,\"module_index\":1}");

            Assert.HasCount(1, world.TargetChanges);
        }

        [TestMethod]
        public void PortBeyond200Metres_IsRejected()
        {
            FakeWorld world = World();
            world.ActivePosition = new Vec(-50.001, 0, 0);

            AssertRejected(world, () => Set(world, "{\"part_id\":10,\"module_index\":1}"), "too far");
        }

        [TestMethod]
        [DataRow(true)]
        [DataRow(false)]
        public void WhileAPlanRuns_SetAndClearAreRejected(bool hasTarget)
        {
            FakeWorld world = World();
            world.Current = hasTarget ? FakeWorld.Targeted(TargetIdentity.Body("Duna")) : null;
            TargetCommands commands = new TargetCommands(world, isPlanRunning: true);

            foreach (Action call in new Action[]
            {
                () => commands.Set(Json.ParseObject("{\"vessel_id\":2}")),
                () => commands.Set(Json.ParseObject("{}")),
                () => commands.Clear(),
            })
            {
                BridgeException error = Assert.ThrowsExactly<BridgeException>(call);
                Assert.AreEqual("bad_request", error.Code);
                Assert.Contains("a plan is running", error.Message);
            }
            Assert.IsEmpty(world.TargetChanges);
        }

        [TestMethod]
        public void WhileAPlanRuns_GetAnswersTheTarget()
        {
            FakeWorld world = World();
            world.Current = FakeWorld.Targeted(TargetIdentity.Body("Duna"));

            Dictionary<string, object> answer = new TargetCommands(world, isPlanRunning: true).Get();

            Assert.AreEqual("body", TargetOf(answer)["kind"]);
        }

        [TestMethod]
        [DataRow(true)]
        [DataRow(false)]
        public void Clear_RemovesTheTargetWithOrWithoutOne(bool hasTarget)
        {
            FakeWorld world = World();
            world.Current = hasTarget ? FakeWorld.Targeted(TargetIdentity.Vessel(OtherVessel, "Craft 2")) : null;

            Dictionary<string, object> answer = new TargetCommands(world, isPlanRunning: false).Clear();

            Assert.IsNull(world.TargetChanges.Single());
            Assert.IsNull(TargetOf(answer));
        }

        [TestMethod]
        public void NoTarget_HasEveryFieldNull()
        {
            Dictionary<string, object> answer = new TargetCommands(World(), isPlanRunning: false).Get();

            CollectionAssert.AreEquivalent(AnswerFields, answer.Keys.ToArray());
            Assert.IsTrue(answer.Values.All(value => value == null));
        }

        /// <summary>
        /// The own reference transform is at (10, 20, 30) with up +y. The target is at (13, 24, 42), and the active vessel moves
        /// at (12, 3, 4) relative to it, both in orbit around a body that moves at (0, 9000, 0).
        /// </summary>
        private static FakeWorld WorldInMotion(TargetIdentity target)
        {
            FakeWorld world = World();
            world.Control = new OwnControlFacts(new PortPose[0], new Pose(new Vec(10, 20, 30), new Vec(0, 1, 0)));
            world.ActiveOrbitVelocities = new[] { new Vec(14, 2203, 4), new Vec(0, 9000, 0) };
            world.Current = FakeWorld.Targeted(target);
            world.TargetState = TargetStateFacts.VesselOrBody(new Vec(13, 24, 42),
                new[] { new Vec(2, 2200, 0), new Vec(0, 9000, 0) });
            return world;
        }

        private static Dictionary<string, object> Get(FakeWorld world)
            => new TargetCommands(world, isPlanRunning: false).Get();

        private static void AssertValue(double expected, object actual)
            => Assert.AreEqual(expected, (double)actual, 1e-6 + 1e-9 * Math.Abs((double)actual));

        private static void AssertValues(Dictionary<string, object> answer, double distance, double speed, double closing)
        {
            AssertValue(distance, answer["distance_m"]);
            AssertValue(speed, answer["relative_speed_mps"]);
            AssertValue(closing, answer["closing_speed_mps"]);
        }

        private static void AssertPort(Dictionary<string, object> answer, double axial, double lateral, double angle)
        {
            Dictionary<string, object> port = (Dictionary<string, object>)answer["port"];
            CollectionAssert.AreEquivalent(
                new[] { "axial_distance_m", "lateral_offset_m", "axis_angle_deg" }, port.Keys.ToArray());
            AssertValue(axial, port["axial_distance_m"]);
            AssertValue(lateral, port["lateral_offset_m"]);
            Assert.AreEqual(angle, (double)port["axis_angle_deg"], 0.001);
        }

        [TestMethod]
        public void VesselTarget_HasItsValuesAndNoPort()
        {
            Dictionary<string, object> answer = Get(WorldInMotion(TargetIdentity.Vessel(2, "Station")));

            AssertValues(answer, 13, 13, 96.0 / 13);
            Assert.IsNull(answer["port"]);
        }

        [TestMethod]
        public void PortTarget_HasItsValuesAndThoseOnThePortAxis()
        {
            FakeWorld world = WorldInMotion(TargetIdentity.Port(2, 10, 3, "Station"));
            world.TargetState = TargetStateFacts.Port(new Pose(new Vec(13, 24, 42), new Vec(0, 0, -2)),
                new[] { new Vec(2, 2200, 0), new Vec(0, 9000, 0) });

            Dictionary<string, object> answer = Get(world);

            AssertValues(answer, 13, 13, 96.0 / 13);
            AssertPort(answer, 12, 5, 90);
        }

        [TestMethod]
        public void BodyTarget_IsMeasuredToItsCentreWithItsOwnVelocityChain()
        {
            FakeWorld world = WorldInMotion(TargetIdentity.Body("Duna"));
            world.TargetState = TargetStateFacts.VesselOrBody(new Vec(3000010, 4000020, 30), new[] { new Vec(14, 11203, 4) });

            Dictionary<string, object> answer = Get(world);

            AssertValues(answer, 5000000, 0, 0);
            Assert.IsNull(answer["port"]);
        }

        [TestMethod]
        public void RootBodyTarget_DiffersByTheWholeVelocityChainOfTheActiveVessel()
        {
            FakeWorld world = WorldInMotion(TargetIdentity.Body("Sun"));
            world.ActiveOrbitVelocities = new[] { new Vec(0, 2200, 0), new Vec(9000, 0, 0) };
            world.TargetState = TargetStateFacts.VesselOrBody(new Vec(10, 1020, 30), new Vec[0]);

            Dictionary<string, object> answer = Get(world);

            AssertValues(answer, 1000, Math.Sqrt(9000.0 * 9000 + 2200.0 * 2200), 2200);
        }

        [TestMethod]
        public void DockingPortOnTheControlPart_IsTheOwnReference()
        {
            FakeWorld world = WorldInMotion(TargetIdentity.Port(2, 10, 3, "Station"));
            world.Control = new OwnControlFacts(new[] { new PortPose(0, new Pose(new Vec(13, 24, 30), new Vec(0, 0, 1))) },
                world.Control.ReferenceTransform);
            world.TargetState = TargetStateFacts.Port(new Pose(new Vec(13, 24, 42), new Vec(0, 0, -1)), new Vec[0]);
            world.ActiveOrbitVelocities = new[] { new Vec(0, 0, 0.5) };

            Dictionary<string, object> answer = Get(world);

            AssertValues(answer, 12, 0.5, 0.5);
            AssertPort(answer, 12, 0, 0);
        }

        [TestMethod]
        public void TargetTheGameIsAboutToDrop_HasEveryFieldNull()
        {
            FakeWorld world = World();
            world.Current = CurrentTargetFacts.Alive(TargetIdentity.Vessel(2, "Station"), sharesMainBodyOrbitDriver: false,
                isBodyAboveMainBody: false, hasTransform: false, isActiveTargetable: false, isOfActiveVessel: false);
            world.TargetState = null;

            Assert.IsTrue(Get(world).Values.All(value => value == null));
        }

        [TestMethod]
        public void Get_AnswersEachKindOfTarget()
        {
            FakeWorld world = World();
            TargetCommands commands = new TargetCommands(world, isPlanRunning: false);

            world.Current = FakeWorld.Targeted(TargetIdentity.Vessel(2, "Station"));
            AssertTarget(TargetOf(commands.Get()), "vessel", 2, null, null, null, "Station");

            world.Current = FakeWorld.Targeted(TargetIdentity.Port(2, 10, 3, "Station"));
            AssertTarget(TargetOf(commands.Get()), "port", 2, 10, 3, null, "Station");

            world.Current = FakeWorld.Targeted(TargetIdentity.Body("Duna"));
            AssertTarget(TargetOf(commands.Get()), "body", null, null, null, "Duna", "Duna");
        }
    }
}
