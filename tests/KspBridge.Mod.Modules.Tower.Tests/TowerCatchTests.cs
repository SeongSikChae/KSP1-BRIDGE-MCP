using KspBridge.Mod.Core;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System;
using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Modules.Tower.Tests
{
    [TestClass]
    public sealed class TowerCatchTests
    {
        private const double FrameS = 0.02;

        /// <summary>More frames than an arm needs for its whole way, closing or opening.</summary>
        private const int WholeWayFrames = 200;

        private const uint Booster = 100;
        private const uint BoosterVessel = 1000;
        private const uint Ship = 200;
        private const uint ShipVessel = 2000;

        /// <summary>The commands on a fake game with one part on each of two vessels, and what they recorded.</summary>
        private sealed class Rig
        {
            private readonly EventLog events = new EventLog(() => 0);

            public Rig(bool build = true)
            {
                World.AddPart(Booster, BoosterVessel, "Booster");
                World.AddPart(Ship, ShipVessel, "Ship");
                Commands = new TowerCommands(World, events, message => Assert.Fail(message));
                if (build)
                    Commands.Create();
            }

            public FakeTowerWorld World { get; } = new FakeTowerWorld();
            public TowerCommands Commands { get; }

            public void Catch(int tower, uint partId)
                => Commands.Catch(new Dictionary<string, object> { ["tower"] = (double)tower, ["part_id"] = (double)partId });

            public void Release(int tower) => Commands.Release(new Dictionary<string, object> { ["tower"] = (double)tower });

            public void Frames(int count = 1)
            {
                for (int i = 0; i < count; i++)
                    Commands.PhysicsUpdate(FrameS);
            }

            /// <summary>One frame with the part of the tower at that height.</summary>
            public void Frame(int tower, uint partId, double height, double offset = 0, double speed = 1, double tilt = 0)
            {
                World.Measure(tower, partId, height, offset, speed, tilt);
                Frames();
            }

            public void StartClosing(int tower, uint partId)
            {
                Catch(tower, partId);
                Frame(tower, partId, 1);
            }

            public void Hold(int tower, uint partId)
            {
                StartClosing(tower, partId);
                World.Tower(tower).ReachBoth();
                Frames();
            }

            public string Answer() => Json.Write(Commands.Get());

            public List<Dictionary<string, object>> Towers()
                => Json.ParseObject(Answer()).Arr("towers", required: true).Cast<Dictionary<string, object>>().ToList();

            public string State(int tower) => Towers()[tower - 1].Str("state");

            public Dictionary<string, object> Caught(int tower) => (Dictionary<string, object>)Towers()[tower - 1]["caught"];

            /// <summary>The events as they go over the wire.</summary>
            public List<Dictionary<string, object>> Events()
                => Json.ParseObject(Json.Write(new Dictionary<string, object> { ["events"] = events.Since(0, EventLog.Capacity) }))
                    .Arr("events", required: true).Cast<Dictionary<string, object>>().ToList();

            public List<Dictionary<string, object>> DataOf(string type)
                => Events().Where(e => e.Str("type") == type).Select(e => e.Obj("data", required: true)).ToList();
        }

        private static void AssertVessel(Dictionary<string, object> fields, uint vesselId, string name)
        {
            Assert.AreEqual((double)vesselId, fields.Num("vessel_id"));
            Assert.AreEqual(name, fields.Str("vessel"));
        }

        private static void AssertRefused(Action request)
        {
            BridgeException refused = Assert.ThrowsExactly<BridgeException>(request);
            Assert.AreEqual("bad_request", refused.Code);
            Assert.IsFalse(string.IsNullOrWhiteSpace(refused.Message));
        }

        [TestMethod]
        public void Create_KeepsHoldingAndArmedTowers()
        {
            Rig rig = new Rig();
            rig.Hold(1, Booster);
            rig.Catch(2, Ship);
            string before = rig.Answer();

            string created = Json.Write(rig.Commands.Create());

            Assert.AreEqual(before, created);
            Assert.AreEqual("holding", rig.State(1));
            AssertVessel(rig.Caught(1), BoosterVessel, "Booster");
            Assert.AreEqual("armed", rig.State(2));
            Assert.AreEqual(1, rig.World.LiveJointCount);
            Assert.AreEqual(1, rig.World.BuildCount(1));
            Assert.AreEqual(0, rig.World.DestroyCount);
            // The part prepared before is still the one tower 2 catches.
            rig.Frame(2, Ship, 1);
            Assert.AreEqual("closing", rig.State(2));
        }

        [TestMethod]
        public void Delete_IsRefusedWhileClosingOrHolding()
        {
            (Action<Rig> Prepare, int Joints)[] busy =
            {
                (rig => rig.StartClosing(1, Booster), 0),
                (rig => rig.Hold(1, Booster), 1),
                (rig => rig.Hold(2, Ship), 1),
            };
            foreach ((Action<Rig> prepare, int joints) in busy)
            {
                Rig rig = new Rig();
                prepare(rig);
                string before = rig.Answer();

                AssertRefused(() => rig.Commands.Delete());

                Assert.AreEqual(before, rig.Answer());
                Assert.AreEqual(joints, rig.World.LiveJointCount);
                Assert.AreEqual(2, rig.World.StandingCount);
            }

            Rig armed = new Rig();
            armed.Catch(1, Booster);
            armed.Catch(2, Ship);

            Dictionary<string, object> deleted = armed.Commands.Delete();

            Assert.IsEmpty(Json.ParseObject(Json.Write(deleted)).Arr("towers", required: true));
            Assert.IsEmpty(armed.Towers());
            Assert.AreEqual(0, armed.World.StandingCount);
        }

        [TestMethod]
        public void ArmingAgain_ReplacesThePreparedPart()
        {
            Rig rig = new Rig();
            rig.Catch(1, Booster);
            rig.Catch(1, Ship);
            Assert.AreEqual("armed", rig.State(1));

            rig.Frame(1, Booster, 1);
            Assert.AreEqual("armed", rig.State(1));
            Assert.IsEmpty(rig.Events());

            rig.Frame(1, Ship, 1);
            Assert.AreEqual("closing", rig.State(1));
        }

        [TestMethod]
        public void TwoTowers_CatchTheirOwnParts_AndHoldTogether()
        {
            Rig rig = new Rig();
            rig.Catch(1, Booster);
            rig.Catch(2, Ship);
            rig.World.Measure(1, Booster, 1);
            rig.World.Measure(2, Ship, 1);
            rig.Frames();
            rig.World.Tower(1).ReachBoth();
            rig.World.Tower(2).ReachBoth();
            rig.Frames();

            Assert.AreEqual("holding", rig.State(1));
            Assert.AreEqual("holding", rig.State(2));
            AssertVessel(rig.Caught(1), BoosterVessel, "Booster");
            AssertVessel(rig.Caught(2), ShipVessel, "Ship");
            List<Dictionary<string, object>> caught = rig.DataOf("vessel_caught");
            CollectionAssert.AreEqual(new double?[] { 1, 2 }, caught.Select(d => d.Num("tower")).ToArray());
            AssertVessel(caught[0], BoosterVessel, "Booster");
            AssertVessel(caught[1], ShipVessel, "Ship");
            Assert.AreEqual(2, rig.World.LiveJointCount);
        }

        [TestMethod]
        public void CatchesTheVesselThatHasThePartNow()
        {
            Rig rig = new Rig();
            rig.Catch(1, Booster);
            rig.World.AddPart(Booster, 3000, "Booster Probe");
            rig.World.Measure(1, Booster, 1);
            rig.Frames();
            rig.World.Tower(1).ReachBoth();
            rig.Frames();

            AssertVessel(rig.Caught(1), 3000, "Booster Probe");
            AssertVessel(rig.DataOf("vessel_caught").Single(), 3000, "Booster Probe");
        }

        [TestMethod]
        public void WithinLimits_ClosesAndHolds_WithoutFurtherRequests()
        {
            Rig rig = new Rig();
            rig.Catch(1, Booster);

            rig.Frame(1, Booster, 1);
            Assert.AreEqual("closing", rig.State(1));

            rig.Frame(1, Booster, -3, offset: 10, speed: 8, tilt: 30);
            rig.Frames();
            Assert.AreEqual("closing", rig.State(1));
            Assert.IsLessThan(ArmMotion.OpenFaceM, rig.World.Tower(1).LeftFaceM);
            Assert.IsLessThan(ArmMotion.OpenFaceM, rig.World.Tower(1).RightFaceM);

            rig.World.Tower(1).ReachBoth();
            rig.Frames(3);

            Assert.AreEqual("holding", rig.State(1));
            Assert.AreEqual(1, rig.World.LiveJointCount);
            Assert.AreEqual(Booster, rig.World.Tower(1).Joints.Single().PartId);
            Assert.AreEqual("vessel_caught", rig.Events().Single().Str("type"));
        }

        [TestMethod]
        public void OneLimitExceeded_DoesNotClose()
        {
            (double Offset, double Speed, double Tilt)[] cases = { (1.8, 1, 0), (0, 1.8, 0), (0, 1, 5.1) };
            foreach ((double offset, double speed, double tilt) in cases)
            {
                Rig rig = new Rig();
                rig.Catch(1, Booster);

                foreach (double height in new[] { 3, 1, -0.5 })
                {
                    rig.Frame(1, Booster, height, offset, speed, tilt);
                    Assert.AreNotEqual("closing", rig.State(1));
                }

                Assert.AreEqual(0, rig.World.Tower(1).ArmMoveCount);
                Assert.AreEqual(0, rig.World.LiveJointCount);
                Assert.IsEmpty(rig.DataOf("vessel_caught"));
            }
        }

        [TestMethod]
        public void HeldVessel_IsJoinedAgainAfterOffRails()
        {
            Rig rig = new Rig();
            rig.Hold(1, Booster);
            FakeTowerWorld.Joint first = rig.World.Tower(1).Joints.Single();

            rig.World.Unload(BoosterVessel);
            rig.Frames(3);

            Assert.AreEqual("holding", rig.State(1));
            AssertVessel(rig.Caught(1), BoosterVessel, "Booster");

            rig.World.Load(BoosterVessel);
            rig.Commands.OnVesselOffRails(ShipVessel);
            Assert.IsFalse(first.IsDisposed);
            rig.Commands.OnVesselOffRails(BoosterVessel);

            Assert.IsTrue(first.IsDisposed);
            Assert.AreEqual(1, rig.World.LiveJointCount);
            Assert.AreEqual(Booster, rig.World.Tower(1).Joints.Last().PartId);
            Assert.AreEqual("holding", rig.State(1));
            Assert.HasCount(1, rig.Events());
        }

        [TestMethod]
        public void Release_OpensAndDoesNotCatchAgain()
        {
            Rig rig = new Rig();
            rig.Hold(1, Booster);
            rig.Hold(2, Ship);
            FakeTowerWorld.Structure first = rig.World.Tower(1);
            Assert.IsLessThan(ArmMotion.OpenFaceM, first.LeftFaceM);
            Dictionary<string, object> other = rig.Towers()[1];
            int otherMoves = rig.World.Tower(2).ArmMoveCount;

            rig.Release(1);
            for (int i = 0; i < WholeWayFrames; i++)
            {
                rig.Frames();
                Assert.AreEqual("open", rig.State(1));
            }

            Assert.IsTrue(first.Joints.All(j => j.IsDisposed));
            Assert.AreEqual(ArmMotion.OpenFaceM, first.LeftFaceM);
            Assert.AreEqual(ArmMotion.OpenFaceM, first.RightFaceM);
            Assert.IsNull(rig.Caught(1));
            Assert.AreEqual(Json.Write(other), Json.Write(rig.Towers()[1]));
            Assert.AreEqual(otherMoves, rig.World.Tower(2).ArmMoveCount);
            Assert.AreEqual(1, rig.World.LiveJointCount);
            Assert.HasCount(2, rig.DataOf("vessel_caught"));
        }

        [TestMethod]
        public void State_FollowsEveryStep()
        {
            Rig rig = new Rig();
            AssertState(rig, "open");
            rig.Catch(1, Booster);
            AssertState(rig, "armed");
            rig.Frame(1, Booster, 1);
            AssertState(rig, "closing");
            rig.World.Tower(1).ReachBoth();
            rig.Frames();
            Assert.AreEqual("holding", rig.State(1));
            AssertVessel(rig.Caught(1), BoosterVessel, "Booster");
            rig.Release(1);
            AssertState(rig, "open");

            foreach (ArmSide[] reaching in new[] { new ArmSide[0], new[] { ArmSide.Left } })
            {
                Rig missing = new Rig();
                missing.StartClosing(1, Booster);
                missing.World.Tower(1).Reach(reaching);
                // Out of the limits, so that the tower does not prepare or catch anything again by itself.
                missing.World.Measure(1, Booster, -3);
                FakeTowerWorld.Structure tower = missing.World.Tower(1);

                for (int i = 0; i < WholeWayFrames && missing.State(1) == "closing"; i++)
                    missing.Frames();

                // Every arm that met nothing went to its inner end before the tower gave up.
                if (!reaching.Contains(ArmSide.Left))
                    Assert.AreEqual(ArmMotion.InnerEndFaceM, tower.LeftFaceM);
                Assert.AreEqual(ArmMotion.InnerEndFaceM, tower.RightFaceM);

                missing.Frames(WholeWayFrames);

                AssertState(missing, "open");
                Assert.AreEqual(0, missing.World.LiveJointCount);
                Assert.IsEmpty(missing.Events());
                Assert.AreEqual(ArmMotion.OpenFaceM, missing.World.Tower(1).LeftFaceM);
                Assert.AreEqual(ArmMotion.OpenFaceM, missing.World.Tower(1).RightFaceM);
            }
        }

        /// <summary>The state of tower 1, which holds nothing.</summary>
        private static void AssertState(Rig rig, string state)
        {
            Assert.AreEqual(state, rig.State(1));
            Assert.IsNull(rig.Caught(1));
        }

        [TestMethod]
        public void CrossingDown_RecordsOneMissWithThatFramesValues()
        {
            Rig descending = new Rig();
            descending.Catch(1, Booster);
            descending.Frame(1, Booster, 3, offset: 3);
            descending.Frame(1, Booster, 1, offset: 3, speed: 1.2, tilt: 2);
            descending.Frame(1, Booster, -0.2, offset: 3, speed: 1.5, tilt: 7);
            descending.Frame(1, Booster, -1, offset: 3, speed: 3, tilt: 9);
            AssertMiss(descending, 3, 1.5, 7, "offset_m", "tilt_deg");

            Rig faraway = new Rig();
            faraway.Catch(1, Booster);
            faraway.Frame(1, Booster, 3, offset: 5000, speed: 90);
            faraway.Frame(1, Booster, -0.2, offset: 5000, speed: 90);
            AssertMiss(faraway, 5000, 90, 0, "offset_m", "surface_mps");

            Rig inRange = new Rig();
            inRange.Catch(1, Booster);
            inRange.Frame(1, Booster, 1, offset: 3);
            inRange.Frame(1, Booster, -0.2, offset: 3);
            AssertMiss(inRange, 3, 1, 0, "offset_m");
        }

        private static void AssertMiss(Rig rig, double offset, double speed, double tilt, params string[] exceeded)
        {
            Dictionary<string, object> miss = rig.DataOf("catch_missed").Single();
            Assert.HasCount(1, rig.Events());
            Assert.AreEqual(1.0, miss.Num("tower"));
            AssertVessel(miss, BoosterVessel, "Booster");
            Assert.AreEqual(offset, miss.Num("offset_m"));
            Assert.AreEqual(speed, miss.Num("surface_mps"));
            Assert.AreEqual(tilt, miss.Num("tilt_deg"));
            CollectionAssert.AreEqual(exceeded, miss.Arr("exceeded", required: true).Cast<string>().ToArray());
            Assert.AreEqual("open", rig.State(1));
        }

        [TestMethod]
        public void NoMiss_BelowRisingOrHolding()
        {
            Rig below = new Rig();
            below.Catch(1, Booster);
            below.Frame(1, Booster, -50);
            below.Frames(3);
            Assert.IsEmpty(below.DataOf("catch_missed"));

            Rig rising = new Rig();
            rising.Catch(1, Booster);
            rising.Frame(1, Booster, -5, offset: 3);
            rising.Frame(1, Booster, 1, offset: 3);
            rising.Frame(1, Booster, 5, offset: 3);
            Assert.IsEmpty(rising.DataOf("catch_missed"));

            Rig holding = new Rig();
            holding.Hold(1, Booster);
            holding.Frame(1, Booster, -1);
            Assert.IsEmpty(holding.DataOf("catch_missed"));

            Rig replaced = new Rig();
            replaced.Catch(1, Booster);
            replaced.Frame(1, Booster, 1, offset: 3);
            replaced.Catch(1, Ship);
            replaced.Frame(1, Ship, -50);
            replaced.Frames(3);
            Assert.IsEmpty(replaced.DataOf("catch_missed"));
        }

        [TestMethod]
        public void Events_OnePerCatchAndRelease()
        {
            Rig rig = new Rig();
            rig.Hold(1, Booster);
            rig.World.Unload(BoosterVessel);
            rig.Frames(3);
            rig.World.Load(BoosterVessel);
            rig.Commands.OnVesselOffRails(BoosterVessel);
            rig.Release(1);
            rig.Frames(3);

            List<Dictionary<string, object>> events = rig.Events();
            CollectionAssert.AreEqual(new[] { "vessel_caught", "vessel_released" }, events.Select(e => e.Str("type")).ToArray());
            foreach (Dictionary<string, object> recorded in events)
            {
                Assert.IsFalse(recorded.ContainsKey("plan_id"));
                Dictionary<string, object> data = recorded.Obj("data", required: true);
                CollectionAssert.AreEquivalent(new[] { "tower", "vessel_id", "vessel" }, data.Keys.ToArray());
                Assert.AreEqual(1.0, data.Num("tower"));
                AssertVessel(data, BoosterVessel, "Booster");
            }
        }

        [TestMethod]
        public void Refusals_LeaveTheTowersUnchanged()
        {
            Rig none = new Rig(build: false);
            AssertRefused(() => none.Catch(1, Booster));
            AssertRefused(() => none.Release(1));
            Assert.IsEmpty(none.Towers());
            Assert.IsEmpty(none.Events());

            // Tower 1 open, tower 2 armed.
            Rig rig = new Rig();
            rig.Catch(2, Ship);
            AssertRefusedUnchanged(rig, () => rig.Catch(1, 999));
            AssertRefusedUnchanged(rig, () => rig.Catch(2, 999));
            AssertRefusedUnchanged(rig, () => rig.Release(1));
            AssertRefusedUnchanged(rig, () => rig.Release(2));
            rig.Frame(2, Ship, 1);
            Assert.AreEqual("closing", rig.State(2));

            // Tower 1 holding, tower 2 closing.
            rig.Hold(1, Booster);
            AssertRefusedUnchanged(rig, () => rig.Catch(1, Ship));
            AssertRefusedUnchanged(rig, () => rig.Catch(2, Booster));
            AssertRefusedUnchanged(rig, () => rig.Release(2));
            rig.World.Tower(2).ReachBoth();
            rig.Frames();
            AssertVessel(rig.Caught(2), ShipVessel, "Ship");
            Assert.AreEqual(Booster, rig.World.Tower(1).Joints.Single().PartId);
        }

        private static void AssertRefusedUnchanged(Rig rig, Action request)
        {
            string towers = rig.Answer();
            int joints = rig.World.LiveJointCount;
            int events = rig.Events().Count;

            AssertRefused(request);

            Assert.AreEqual(towers, rig.Answer());
            Assert.AreEqual(joints, rig.World.LiveJointCount);
            Assert.AreEqual(events, rig.Events().Count);
        }
    }
}
