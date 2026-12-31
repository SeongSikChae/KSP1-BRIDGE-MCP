using KspBridge.Mod.Core;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System;
using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Modules.Tower.Tests
{
    [TestClass]
    public sealed class TowerCommandsTests
    {
        private static TowerCommands NewCommands(FakeTowerWorld world)
            => new TowerCommands(world, new EventLog(() => 0), message => Assert.Fail(message));

        /// <summary>The answer as it goes over the wire.</summary>
        private static Dictionary<string, object> Wire(Dictionary<string, object> answer) => Json.ParseObject(Json.Write(answer));

        private static List<Dictionary<string, object>> TowersOf(Dictionary<string, object> answer)
            => Wire(answer).Arr("towers", required: true).Cast<Dictionary<string, object>>().ToList();

        private static double[] NumbersOf(Dictionary<string, object> answer)
            => TowersOf(answer).Select(t => t.Num("tower", required: true).Value).ToArray();

        [TestMethod]
        public void CreateTwice_BuildsOnlyOnce()
        {
            FakeTowerWorld world = new FakeTowerWorld();
            TowerCommands commands = NewCommands(world);

            commands.Create();
            Dictionary<string, object> second = commands.Create();

            CollectionAssert.AreEqual(new[] { 1.0, 2.0 }, NumbersOf(second));
            Assert.AreEqual(1, world.BuildCount(1));
            Assert.AreEqual(1, world.BuildCount(2));
            Assert.AreEqual(0, world.DestroyCount);
        }

        [TestMethod]
        public void Delete_RemovesBoth_AndSucceedsWithoutTowers()
        {
            FakeTowerWorld world = new FakeTowerWorld();
            TowerCommands commands = NewCommands(world);

            Assert.IsEmpty(TowersOf(commands.Delete()));

            commands.Create();
            Dictionary<string, object> deleted = commands.Delete();

            Assert.AreEqual(0, world.StandingCount);
            Assert.IsEmpty(TowersOf(deleted));
            Assert.IsEmpty(TowersOf(commands.Get()));
            CollectionAssert.AreEqual(new[] { 1.0, 2.0 }, NumbersOf(commands.Create()));
        }

        [TestMethod]
        public void RemoveAll_LeavesNoTowers_AndAllowsCreate()
        {
            FakeTowerWorld world = new FakeTowerWorld();
            TowerCommands commands = NewCommands(world);
            commands.Create();

            commands.RemoveAll();

            Assert.AreEqual(0, world.StandingCount);
            Assert.IsEmpty(TowersOf(commands.Get()));
            CollectionAssert.AreEqual(new[] { 1.0, 2.0 }, NumbersOf(commands.Create()));
            Assert.AreEqual(2, world.StandingCount);
        }

        [TestMethod]
        public void Create_LeavesNoTowers_WhenOneCannotBeBuilt()
        {
            FakeTowerWorld world = new FakeTowerWorld { FailingTower = 2 };
            TowerCommands commands = NewCommands(world);

            Assert.ThrowsExactly<InvalidOperationException>(() => commands.Create());

            Assert.AreEqual(0, world.StandingCount);
            Assert.IsEmpty(TowersOf(commands.Get()));
        }

        [TestMethod]
        public void View_ListsBothSitesWithTheSpecValues()
        {
            TowerCommands commands = NewCommands(new FakeTowerWorld());

            Dictionary<string, object> before = Wire(commands.Get());
            commands.Create();
            Dictionary<string, object> after = commands.Get();

            Assert.IsEmpty(before.Arr("towers", required: true));
            AssertLimits(before.Obj("limits", required: true));
            AssertLimits(Wire(after).Obj("limits", required: true));

            List<Dictionary<string, object>> towers = TowersOf(after);
            Assert.HasCount(2, towers);
            AssertTower(towers[0], 1, -0.144954, -74.567228, 90);
            AssertTower(towers[1], 2, -0.159278, -74.605425, 90);
        }

        private static void AssertLimits(Dictionary<string, object> limits)
        {
            CollectionAssert.AreEquivalent(new[] { "height_m", "offset_m", "surface_mps", "tilt_deg" }, limits.Keys.ToArray());
            Assert.AreEqual(2.0, limits.Num("height_m"));
            Assert.AreEqual(1.7, limits.Num("offset_m"));
            Assert.AreEqual(1.7, limits.Num("surface_mps"));
            Assert.AreEqual(5.0, limits.Num("tilt_deg"));
        }

        private static void AssertTower(Dictionary<string, object> tower, int number, double latitude, double longitude,
            double heading)
        {
            CollectionAssert.AreEquivalent(
                new[]
                {
                    "tower", "latitude_deg", "longitude_deg", "heading_deg", "ground_altitude_m", "catch_altitude_m", "state",
                    "caught",
                },
                tower.Keys.ToArray());
            Assert.AreEqual((double)number, tower.Num("tower"));
            Assert.AreEqual(latitude, tower.Num("latitude_deg"));
            Assert.AreEqual(longitude, tower.Num("longitude_deg"));
            Assert.AreEqual(heading, tower.Num("heading_deg"));
            Assert.AreEqual(FakeTowerWorld.GroundAltitudeOf(number), tower.Num("ground_altitude_m"));
            Assert.AreEqual(FakeTowerWorld.GroundAltitudeOf(number) + 30, tower.Num("catch_altitude_m"));
            Assert.AreEqual("open", tower.Str("state"));
            Assert.IsNull(tower["caught"]);
        }
    }
}
