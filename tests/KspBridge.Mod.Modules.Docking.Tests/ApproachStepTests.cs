using KspBridge.Mod.Core;
using KspBridge.Mod.Modules.Ascent;
using KspBridge.Mod.Modules.Control;
using KspBridge.Mod.Modules.Flight;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System;
using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Modules.Docking.Tests
{
    [TestClass]
    public sealed class ApproachStepTests
    {
        private ApproachTestPlan plan;

        private FakeApproachWorld World => plan.World;

        [TestInitialize]
        public void Init() => plan = new ApproachTestPlan();

        // ---- the start (R03-R1, R03-R2)

        [TestMethod]
        [DataRow("no target")]
        [DataRow("a body")]
        [DataRow("not loaded")]
        [DataRow("another body")]
        [DataRow("on the surface")]
        [DataRow("target on the surface")]
        [DataRow("not controllable")]
        [DataRow("no engine")]
        public void OneConditionTrue_FailsTheStart_AndWritesNothing(string condition)
        {
            switch (condition)
            {
                case "no target": World.Target = null; break;
                case "a body": World.Target = ApproachTarget.Body(); break;
                case "not loaded": World.Target = ApproachTarget.Craft(new object(), false, true, false); break;
                case "another body": World.Target = ApproachTarget.Craft(new object(), true, false, false); break;
                case "on the surface": World.IsOnSurface = true; break;
                case "target on the surface": World.Target = ApproachTarget.Craft(new object(), true, true, true); break;
                case "not controllable": World.IsControllable = false; break;
                case "no engine": World.HasRunningEngine = false; break;
                default: Assert.Fail(condition); break;
            }

            RecordingPlanScope scope = new RecordingPlanScope();
            Assert.ThrowsExactly<InvalidOperationException>(() => ApproachStart.Run(World, scope));
            plan.Submit();
            plan.Frame();

            Assert.AreEqual(EndReasons.StepFailed, plan.Coordinator.LastSummary["end_reason"]);
            Assert.AreEqual(0, World.ThrottleWrites.Count);
            Assert.AreEqual(0, World.SasWrites);
            Assert.AreEqual(0, World.CutRegistrations);
            Assert.AreEqual(0, scope.Released.Count);
        }

        [TestMethod]
        public void WithNoConditionTrue_TurnsSasOff_ReleasesTheHold_AndArmsTheThrottleCut()
        {
            RecordingPlanScope scope = new RecordingPlanScope();

            ApproachStart.Run(World, scope);

            Assert.AreEqual(1, World.SasWrites);
            CollectionAssert.AreEqual(new[] { "approach" }, scope.Released);
            Assert.AreEqual(1, World.CutRegistrations);
        }

        // ---- completion (R03-R5, R03-R6)

        [TestMethod]
        [DataRow(false)]
        [DataRow(true)]
        public void Completion_StopsTheThrottle_RecordsTheEvent_AndHoldsTheAttitudeOfThatFrame(bool isPort)
        {
            World.TargetPosition = new Vec(0, 40, 0);
            World.PortAxis = isPort ? new Vec(0, -1, 0) : (Vec?)null;
            if (isPort)
                World.TargetPosition = new Vec(1, 51, 0);
            World.Nose = new Vec(0.6, 0, 0.8);
            World.Top = new Vec(-0.8, 0, 0.6);
            World.Right = new Vec(0, 1, 0);
            World.Velocity = new Vec(0, 0.3, 0);

            plan.Submit();
            plan.Frame();

            Dictionary<string, object> data = (Dictionary<string, object>)plan.Recorded("approach_completed").Single()["data"];
            CollectionAssert.AreEquivalent(new[] { "distance_m", "min_distance_m", "relative_speed_mps" }, data.Keys.ToArray());
            Assert.AreEqual(isPort ? Math.Sqrt(1 + 51 * 51) : 40, (double)data["distance_m"], 1e-9);
            Assert.AreEqual(data["distance_m"], data["min_distance_m"]);
            Assert.AreEqual(0.3, (double)data["relative_speed_mps"], 1e-9);
            Assert.AreEqual(0, World.ThrottleWrites.Last());

            AoaLimit.PitchHeading(new Vec(0.6, 0, 0.8), new Vec(0, 0, 1), new Vec(0, 1, 0), new Vec(1, 0, 0), 0,
                out double pitch, out double heading);
            Dictionary<string, object> hold = (Dictionary<string, object>)plan.Coordinator.CurrentSummaryWithProgress()["hold"];
            Assert.AreEqual("attitude", hold["type"]);
            Dictionary<string, object> expected = AttitudeTarget.PitchHeading(pitch, heading, null).Describe();
            CollectionAssert.AreEquivalent(expected.ToList(), ((Dictionary<string, object>)hold["target"]).ToList());
        }

        [TestMethod]
        public void NearButFasterThanTheStopSpeed_DoesNotComplete()
        {
            World.TargetPosition = new Vec(0, 40, 0);
            World.Velocity = new Vec(0, 0.6, 0);

            plan.Submit();
            plan.Frame();

            Assert.AreEqual(0, plan.Recorded("approach_completed").Count);
            Assert.IsTrue(plan.Coordinator.Running);
        }

        // ---- failures while running (R03-R7, R03-R8)

        [TestMethod]
        [DataRow("no target")]
        [DataRow("another target")]
        [DataRow("not loaded")]
        [DataRow("not controllable")]
        [DataRow("no engine")]
        public void AFailureWhileRunning_FailsThatFrame_WithThrottleZero(string failure)
        {
            object identity = World.Target.Identity;
            plan.Submit();
            for (int i = 0; i < 100; i++)
                plan.Frame();
            Assert.IsTrue(plan.Coordinator.Running);
            Assert.IsTrue(World.Throttle > 0, "the step is burning");

            switch (failure)
            {
                case "no target": World.Target = null; break;
                case "another target": World.Target = FakeApproachWorld.Craft(new object()); break;
                case "not loaded": World.Target = ApproachTarget.Craft(identity, false, true, false); break;
                case "not controllable": World.IsControllable = false; break;
                case "no engine": World.HasRunningEngine = false; break;
                default: Assert.Fail(failure); break;
            }
            plan.Frame();

            Assert.IsFalse(plan.Coordinator.Running);
            Assert.AreEqual(EndReasons.StepFailed, plan.Coordinator.LastSummary["end_reason"]);
            Assert.AreEqual(0, World.Throttle);
            Assert.AreEqual(0, World.ThrottleWrites.Last());
        }

        // ---- step_progress (C03-I1, R03-A9)

        [TestMethod]
        [DataRow(false)]
        [DataRow(true)]
        public void Progress_GivesTheValuesOfTheGameAtTheRequest_AndTheThrottleOfTheFrame(bool isPort)
        {
            World.TargetPosition = new Vec(30, 180, -20);
            World.TargetVelocity = new Vec(2, -1, 0.5);
            World.Velocity = new Vec(2.5, 0.5, 0);
            World.PortAxis = isPort ? new Vec(0, -1, 0) : (Vec?)null;
            plan.Submit();

            foreach (int frames in new[] { 1, 200, 900 })
            {
                for (int i = 0; i < frames; i++)
                    plan.Frame();

                Vec arrival = isPort ? World.TargetPosition + new Vec(0, -50, 0) : World.TargetPosition;
                Dictionary<string, object> progress = plan.Progress();
                CollectionAssert.AreEquivalent(
                    new[] { "distance_m", "arrival_distance_m", "relative_speed_mps", "closing_speed_mps", "throttle" },
                    progress.Keys.ToArray());
                AssertNear(World.Distance, (double)progress["distance_m"]);
                AssertNear((arrival - World.Position).Length, (double)progress["arrival_distance_m"]);
                AssertNear(World.RelativeSpeed, (double)progress["relative_speed_mps"]);
                AssertNear(World.ClosingSpeed, (double)progress["closing_speed_mps"]);
                Assert.AreEqual(World.ThrottleWrites.Last(), (double)progress["throttle"]);
            }
        }

        /// <summary>The tolerance of R01-R14.</summary>
        private static void AssertNear(double expected, double actual)
            => Assert.AreEqual(expected, actual, 1e-6 + 1e-9 * Math.Abs(expected));
    }
}
