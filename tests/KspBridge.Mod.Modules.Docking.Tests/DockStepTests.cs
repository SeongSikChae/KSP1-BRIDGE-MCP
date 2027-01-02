using KspBridge.Mod.Core;
using KspBridge.Mod.Modules.Flight;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System;
using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Modules.Docking.Tests
{
    [TestClass]
    public sealed class DockStepTests
    {
        private DockTestPlan plan;

        private FakeDockWorld World => plan.World;

        [TestInitialize]
        public void Init() => plan = new DockTestPlan();

        private static DockArgs Args() => DockArgs.Read(Json.ParseObject("{" + DockTestPlan.PortInputs + "}"));

        // ---- the start (R03-R9, R03-R10, R03-R11)

        [TestMethod]
        [DataRow("no target")]
        [DataRow("not a port")]
        [DataRow("not loaded")]
        [DataRow("no control port")]
        [DataRow("control not ready")]
        [DataRow("target not ready")]
        [DataRow("no common size")]
        [DataRow("no size at all")]
        [DataRow("only one gendered")]
        [DataRow("same gender")]
        [DataRow("both female")]
        [DataRow("only one snaps")]
        [DataRow("other snap offset")]
        [DataRow("another body")]
        [DataRow("on the surface")]
        [DataRow("not controllable")]
        [DataRow("behind the target port")]
        [DataRow("level with the target port")]
        public void OneConditionTrue_FailsTheStart_AndWritesNothing(string condition)
        {
            switch (condition)
            {
                case "no target": World.HasTarget = false; break;
                case "not a port": World.IsTargetPort = false; break;
                case "not loaded": World.IsTargetLoaded = false; break;
                case "no control port": World.HasControlPort = false; break;
                case "control not ready": World.ControlState = "Disengage"; break;
                case "target not ready": World.TargetState = "Docked (docker)"; break;
                case "no common size": World.TargetSizes = new[] { "size0", "size2" }; break;
                case "no size at all": World.ControlSizes = new string[0]; break;
                case "only one gendered": World.TargetGendered = true; break;
                case "same gender": World.ControlGendered = World.TargetGendered = true; break;
                case "both female":
                    World.ControlGendered = World.TargetGendered = true;
                    World.ControlFemale = World.TargetFemale = true;
                    break;
                case "only one snaps": World.ControlSnaps = true; break;
                case "other snap offset": World.ControlSnaps = World.TargetSnaps = true; World.TargetSnapOffset = 45; break;
                case "another body": World.IsAtSameBody = false; break;
                case "on the surface": World.IsOnSurface = true; break;
                case "not controllable": World.IsControllable = false; break;
                case "behind the target port": World.PlacePort(-0.5, 0); break;
                case "level with the target port": World.PlacePort(0, 1); break;
                default: Assert.Fail(condition); break;
            }

            RecordingPlanScope scope = new RecordingPlanScope();
            Assert.ThrowsExactly<InvalidOperationException>(() => DockStart.Run(World, scope, Args()));
            plan.Submit();
            plan.Frame();

            Assert.AreEqual(EndReasons.StepFailed, plan.Coordinator.LastSummary["end_reason"]);
            Assert.AreEqual(0, World.ControlPointWrites);
            Assert.AreEqual(0, World.SasWrites);
            Assert.AreEqual(0, World.RcsWrites);
            Assert.AreEqual(0, World.ThrottleWrites.Count);
            Assert.AreEqual(0, scope.Released.Count);
        }

        [TestMethod]
        public void WithNoConditionTrue_MakesTheFiveWrites_AndControlsFromThePort()
        {
            World.ControlGendered = World.TargetGendered = true;
            World.ControlFemale = true;
            World.ControlSnaps = World.TargetSnaps = true;
            World.ControlSizes = new[] { "size0", "size1" };
            RecordingPlanScope scope = new RecordingPlanScope();

            DockStart.Run(World, scope, Args());

            Assert.AreEqual(1, World.ControlPointWrites);
            Assert.AreEqual("part of the control port", World.ControlReferencePart);
            Assert.AreSame(World.ControlModule, World.ControlReferenceTransform);
            Assert.AreEqual(1, World.SasWrites);
            Assert.AreEqual(1, World.RcsWrites);
            CollectionAssert.AreEqual(new[] { "dock" }, scope.Released);
            CollectionAssert.AreEqual(new[] { 0.0 }, World.ThrottleWrites);
        }

        // ---- the start in physics time warp (R03-R24)

        [TestMethod]
        public void TargetOnRails_InPhysicsWarp_FailsTheStart_SayingHowToReleaseTheWarp()
        {
            World.IsPhysicsWarp = true;
            World.IsTargetOnRails = true;

            RecordingPlanScope scope = new RecordingPlanScope();
            Assert.ThrowsExactly<InvalidOperationException>(() => DockStart.Run(World, scope, Args()));
            plan.Submit();
            plan.Frame();

            Assert.AreEqual(EndReasons.StepFailed, plan.Coordinator.LastSummary["end_reason"]);
            string detail = (string)plan.Coordinator.LastSummary["end_detail"];
            StringAssert.Contains(detail, "physics time warp keeps the target vessel on rails");
            StringAssert.Contains(detail, "release the warp first (set_time_warp rate 1)");
            Assert.AreEqual(0, World.ControlPointWrites);
            Assert.AreEqual(0, World.SasWrites);
            Assert.AreEqual(0, World.RcsWrites);
            Assert.AreEqual(0, World.ThrottleWrites.Count);
            Assert.AreEqual(0, scope.Released.Count);
        }

        [TestMethod]
        [DataRow(true, false)]
        [DataRow(false, true)]
        public void PhysicsWarpOrTargetOnRails_Alone_LetsTheStepStart(bool isPhysicsWarp, bool isTargetOnRails)
        {
            World.IsPhysicsWarp = isPhysicsWarp;
            World.IsTargetOnRails = isTargetOnRails;

            plan.Submit();
            plan.Frame();

            Assert.IsTrue(plan.IsRunning);
            Assert.AreEqual(1, World.ControlPointWrites);
        }

        // ---- while running (R03-R11, R03-R16)

        [TestMethod]
        public void WhileRunning_KeepsTheThrottleAtZero()
        {
            plan.Submit();
            for (int frame = 0; frame < 5; frame++)
                plan.Frame();

            Assert.IsTrue(plan.IsRunning);
            Assert.AreEqual(0f, plan.State.mainThrottle);
            Assert.IsTrue(World.ThrottleWrites.Count >= 5);
            Assert.IsTrue(World.ThrottleWrites.All(throttle => throttle == 0));
        }

        [TestMethod]
        [DataRow("Acquire")]
        [DataRow("Acquire (dockee)")]
        public void PortsBeingAcquired_AreSteeredOn(string state)
        {
            plan.Submit();
            plan.Frame();
            World.ControlState = state;
            World.TargetState = state;
            plan.Frame();

            Assert.IsTrue(plan.IsRunning);
            Assert.AreNotEqual(0, World.InputOf(plan.State).Length);
        }

        [TestMethod]
        [DataRow("no target")]
        [DataRow("not a port")]
        [DataRow("another port")]
        [DataRow("port on another vessel")]
        [DataRow("not loaded")]
        [DataRow("no control port")]
        [DataRow("control port disengaged")]
        [DataRow("target port disengaged")]
        [DataRow("not controllable")]
        public void EachEvent_FailsTheStepOnThatFrame_WithNoTranslation(string happening)
        {
            plan.Submit();
            plan.Frame();
            Assert.IsTrue(plan.IsRunning);
            Assert.AreNotEqual(0, World.InputOf(plan.State).Length);

            switch (happening)
            {
                case "no target": World.HasTarget = false; break;
                case "not a port": World.IsTargetPort = false; break;
                case "another port": World.TargetPortIdentity = new object(); break;
                case "port on another vessel": World.TargetCraftIdentity = new object(); break;
                case "not loaded": World.IsTargetLoaded = false; break;
                case "no control port": World.HasControlPort = false; break;
                case "control port disengaged": World.ControlState = "Disengage"; break;
                case "target port disengaged": World.TargetState = "Disengage"; break;
                case "not controllable": World.IsControllable = false; break;
                default: Assert.Fail(happening); break;
            }

            // The controls are asked for before the plan judges the event too.
            Assert.AreEqual(0, World.InputOf(plan.Control()).Length);
            plan.Frame();

            Assert.AreEqual(EndReasons.StepFailed, plan.Coordinator.LastSummary["end_reason"]);
            Assert.AreEqual(0, World.InputOf(plan.State).Length);
        }

        // ---- R03-R15

        [TestMethod]
        public void OnTheLastStretch_WhileNotAligned_NoInputPushesTowardTheTargetPort()
        {
            Random random = new Random(1);
            plan.Submit();
            plan.Frame();
            int checkedFrames = 0;
            int withTranslation = 0;

            for (int i = 0; checkedFrames < 2000; i++)
            {
                // Every fourth vessel looks at the target port through a port on its side.
                World.PortLocal = i % 4 == 0 ? new Vec(1, 0, 0) : i % 4 == 1 ? RandomDirection(random) : new Vec(0, 1, 0);
                FaceTheTargetPort();
                World.Turn(RandomDirection(random), (i % 2 == 0 ? 0.1 : Math.PI) * random.NextDouble());
                World.PlacePort(Between(random, -0.5, 1), Between(random, -0.3, 0.3));
                World.Velocity = RandomDirection(random) * Between(random, 0, 1);
                World.RcsAcceleration = Between(random, 0.05, 3);

                DockValues values = World.Values;
                if (values.AxisAngleDeg <= 3 && values.LateralOffsetM <= 0.05)
                    continue;
                checkedFrames++;

                FlightCtrlState state = plan.Control();

                Vec input = World.InputOf(state);
                Assert.IsTrue(Vec.Dot(input, -FakeDockWorld.TargetAxis) <= 1e-12,
                    "state " + i + " pushes toward the port by " + Vec.Dot(input, -FakeDockWorld.TargetAxis));
                // A thruster turned 45 degrees still gets more than RCS's 0.05 of every component.
                foreach (float component in new[] { state.X, state.Y, state.Z })
                    Assert.IsTrue(component == 0 || Math.Abs(component) * Math.Sqrt(0.5) > 0.05 && Math.Abs(component) <= 1,
                        "" + component);
                if (input.Length > 0)
                    withTranslation++;
            }

            Assert.IsTrue(withTranslation > 1500, "only " + withTranslation + " frames translate");
        }

        // ---- R03-R17

        [TestMethod]
        public void Progress_HasTheFiveValuesMeasuredFromTheControlPort()
        {
            Random random = new Random(2);
            plan.Submit();
            plan.Frame();

            for (int i = 0; i < 200; i++)
            {
                World.PortLocal = i % 2 == 0 ? new Vec(1, 0, 0) : RandomDirection(random);
                World.Turn(RandomDirection(random), Math.PI * random.NextDouble());
                World.PlacePort(Between(random, 0.1, 20), Between(random, -3, 3));
                World.Velocity = RandomDirection(random) * Between(random, 0, 3);
                World.TargetVelocity = RandomDirection(random) * Between(random, 0, 3);

                Dictionary<string, object> progress = plan.Progress();

                CollectionAssert.AreEquivalent(new[] { "axial_distance_m", "lateral_offset_m", "axis_angle_deg",
                    "closing_speed_mps", "relative_speed_mps" }, progress.Keys.ToArray());
                Vec fromPort = World.NodePosition - World.TargetPosition;
                Vec velocity = World.Velocity - World.TargetVelocity;
                double axial = Vec.Dot(fromPort, FakeDockWorld.TargetAxis);
                AssertNear(axial, (double)progress["axial_distance_m"]);
                AssertNear((fromPort - FakeDockWorld.TargetAxis * axial).Length, (double)progress["lateral_offset_m"]);
                double cosine = Math.Max(-1, Math.Min(1, Vec.Dot(World.PortForward, -FakeDockWorld.TargetAxis)));
                Assert.AreEqual(Math.Acos(cosine) * 180 / Math.PI, (double)progress["axis_angle_deg"], 0.001);
                AssertNear(Vec.Dot(velocity, -fromPort.Normalized()), (double)progress["closing_speed_mps"]);
                AssertNear(velocity.Length, (double)progress["relative_speed_mps"]);
            }
        }

        [TestMethod]
        public void Progress_IsNothingOnceTheTargetOrThePortIsAnother()
        {
            plan.Submit();
            plan.Frame();
            Assert.IsNotNull(plan.Progress());

            World.TargetPortIdentity = new object();

            Assert.IsNull(plan.Progress());
        }

        // ---- R03-R22

        [TestMethod]
        public void TheDescription_NamesTheInputsTheValuesAndTheEndReason()
        {
            string description = new DockStepType(context => World).Describe();

            foreach (string word in new[] { "part_id", "module_index", "max_speed_mps", "final_speed_mps", "axial_distance_m",
                "lateral_offset_m", "axis_angle_deg", "closing_speed_mps", "relative_speed_mps", "set_target", "docked",
                "Acquire (dockee)" })
                StringAssert.Contains(description, word);
        }

        /// <summary>Turns the vessel so that its control port faces the target port.</summary>
        private void FaceTheTargetPort()
        {
            Vec from = World.PortForward;
            Vec to = -FakeDockWorld.TargetAxis;
            Vec across = new Vec(from.Y * to.Z - from.Z * to.Y, from.Z * to.X - from.X * to.Z, from.X * to.Y - from.Y * to.X);
            if (across.Length > 1e-9)
                World.Turn(across, Math.Atan2(across.Length, Vec.Dot(from, to)));
            else if (Vec.Dot(from, to) < 0)
                World.Turn(new Vec(0, 0, 1), Math.PI);
        }

        private static double Between(Random random, double from, double to) => from + (to - from) * random.NextDouble();

        private static Vec RandomDirection(Random random)
            => new Vec(Between(random, -1, 1), Between(random, -1, 1), Between(random, -1, 1)).Normalized();

        /// <summary>The tolerance of R01-R14.</summary>
        private static void AssertNear(double expected, double actual)
            => Assert.AreEqual(expected, actual, 1e-6 + 1e-9 * Math.Abs(expected));
    }
}
