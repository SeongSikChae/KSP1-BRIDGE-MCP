using KspBridge.Mod.Modules.Flight;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System;

namespace KspBridge.Mod.Modules.Docking.Tests
{
    /// <summary>The step dock closing the loop with a point-mass game until the ports are in capture range.</summary>
    [TestClass]
    public sealed class DockFeedbackTests
    {
        private const double CaptureDistanceM = 0.06;
        private const double CaptureAngleDeg = 3.6;
        private const double CaptureSpeedMps = 0.3;

        private static readonly Vec Up = new Vec(0, 0, 1);

        [TestMethod]
        [DataRow(0.5, 0.0, DisplayName = "weak RCS")]
        [DataRow(0.1, 0.0, DisplayName = "very weak RCS")]
        [DataRow(2.0, 0.0, DisplayName = "strong RCS")]
        [DataRow(0.5, 0.105, DisplayName = "translation tilts the vessel: 6 degrees at full input")]
        [DataRow(2.0, 0.105, DisplayName = "strong RCS that tilts the vessel")]
        [DataRow(0.1, 0.105, DisplayName = "very weak RCS that tilts the vessel")]
        public void From3mOffToTheSideAndTurnedAway_ReachesTheCaptureRange(double rcsAcceleration, double disturbance)
        {
            DockTestPlan plan = new DockTestPlan();
            FakeDockWorld world = plan.World;
            world.RcsAcceleration = rcsAcceleration;
            world.Disturbance = disturbance;
            world.Turn(Up, 30 * Math.PI / 180);
            world.PlacePort(3, 0.5);

            Run run = Fly(plan, 120);

            Assert.IsTrue(run.IsCaptured, run.ToString());
            Assert.IsTrue(run.WorstFinalSpeed <= 0.25, run.ToString());
            Assert.IsTrue(run.WorstSpeed <= 1.1, run.ToString());
        }

        /// <summary>With RCS this weak the input stays large for seconds: unlimited, it would tilt the vessel 6 degrees.</summary>
        [TestMethod]
        public void TiltingByTranslation_IsKeptSmallByLimitingTheInput()
        {
            DockTestPlan plan = new DockTestPlan();
            FakeDockWorld world = plan.World;
            world.RcsAcceleration = 0.1;
            world.Disturbance = 0.105;
            world.PlacePort(20, 3);
            plan.Submit();

            double worstAngle = 0;
            for (int frame = 0; frame < 1500; frame++)
            {
                plan.Frame();
                worstAngle = Math.Max(worstAngle, world.Values.AxisAngleDeg);
            }

            Assert.IsTrue(worstAngle < 3, "angle " + worstAngle);
        }

        [TestMethod]
        public void FromTheSideOfTheVessel_ReachesTheCaptureRange()
        {
            DockTestPlan plan = new DockTestPlan();
            FakeDockWorld world = plan.World;
            world.PortLocal = new Vec(1, 0, 0);
            world.PlacePort(3, -0.5);

            Run run = Fly(plan, 120);

            Assert.IsTrue(run.IsCaptured, run.ToString());
            Assert.IsTrue(run.WorstFinalSpeed <= 0.25, run.ToString());
        }

        [TestMethod]
        [DataRow(0.0)]
        [DataRow(0.105)]
        public void WithLowerLimits_FromFarAway_StaysWithinThem(double disturbance)
        {
            DockTestPlan plan = new DockTestPlan();
            FakeDockWorld world = plan.World;
            world.Disturbance = disturbance;
            world.PlacePort(20, 1);

            Run run = Fly(plan, 600, ",\"max_speed_mps\":0.5,\"final_speed_mps\":0.1", maxSpeed: 0.5, finalSpeed: 0.1);

            Assert.IsTrue(run.IsCaptured, run.ToString());
            Assert.IsTrue(run.WorstSpeed <= 0.6, run.ToString());
            Assert.IsTrue(run.WorstFinalSpeed <= 0.15, run.ToString());
        }

        [TestMethod]
        [DataRow(1.5, 20)]
        [DataRow(1.5, 8)]
        public void StartingTooFast_SlowsBelowTheLimitAndStaysThere(double speed, double axialM)
        {
            DockTestPlan plan = new DockTestPlan();
            FakeDockWorld world = plan.World;
            world.PlacePort(axialM, 0.3);
            world.Velocity = -FakeDockWorld.TargetAxis * speed;

            Run run = Fly(plan, 600, ",\"max_speed_mps\":0.5,\"final_speed_mps\":0.1", maxSpeed: 0.5, finalSpeed: 0.1);

            Assert.IsTrue(run.IsCaptured, run.ToString());
            Assert.IsTrue(run.SlowedAtAxialM > axialM / 2, run.ToString());
            Assert.IsTrue(run.WorstSpeed <= 0.6, run.ToString());
            Assert.IsTrue(run.WorstFinalSpeed <= 0.15, run.ToString());
        }

        [TestMethod]
        [DataRow(0.5, 0.105, 0.0)]
        [DataRow(0.5, 0.105, 1.0)]
        [DataRow(0.2, 0.05, 0.0)]
        public void BrakingAVesselThatTranslationTilts_IsAtTheFinalSpeedOnTheLastStretch(double rcsAcceleration,
            double disturbance, double startSpeed)
        {
            DockTestPlan plan = new DockTestPlan();
            FakeDockWorld world = plan.World;
            world.RcsAcceleration = rcsAcceleration;
            world.Disturbance = disturbance;
            world.PlacePort(20, 0);
            world.Velocity = -FakeDockWorld.TargetAxis * startSpeed;

            Run run = Fly(plan, 200);

            Assert.IsTrue(run.IsCaptured, run.ToString());
            Assert.IsTrue(run.WorstFinalSpeed <= 0.25, run.ToString());
        }

        /// <summary>
        /// A thruster turned 45 degrees takes 0.71 of an input along an axis, so an input has to be well above RCS's 0.05 to
        /// move the vessel.
        /// </summary>
        [TestMethod]
        [DataRow(5.0, 0.06, 0.0)]
        [DataRow(5.0, 0.5, 0.0)]
        [DataRow(5.0, 0.06, 45.0)]
        [DataRow(5.0, 0.5, 45.0)]
        [DataRow(2.7, 0.1, 0.0)]
        [DataRow(2.7, 0.1, 45.0)]
        [DataRow(4.0, 0.1, 0.0)]
        [DataRow(4.0, 0.1, 45.0)]
        [DataRow(10.0, 0.06, 0.0)]
        [DataRow(10.0, 0.06, 45.0)]
        public void AtRestOnTheLastStretchBesideTheAxis_AlignsAndComesIntoTheCaptureDistance(double rcsAcceleration,
            double lateralM, double thrusterTurnDeg)
        {
            DockTestPlan plan = new DockTestPlan();
            FakeDockWorld world = plan.World;
            world.RcsAcceleration = rcsAcceleration;
            world.ThrusterTurn = thrusterTurnDeg * Math.PI / 180;
            world.PlacePort(0.9, lateralM);

            Run run = Fly(plan, 60, ",\"max_speed_mps\":0.5,\"final_speed_mps\":0.1", maxSpeed: 0.5, finalSpeed: 0.1);

            Assert.IsTrue(run.IsAligned, run.ToString());
            Assert.IsTrue(run.IsCaptured, run.ToString());
            Assert.IsTrue(run.WorstFinalSpeed <= 0.15, run.ToString());
        }

        [TestMethod]
        [DataRow(2.7, 0.0)]
        [DataRow(2.7, 45.0)]
        [DataRow(4.0, 0.0)]
        [DataRow(4.0, 45.0)]
        public void WithLowerLimitsAndStrongRcs_ReachesTheCaptureRangeWithinThem(double rcsAcceleration, double thrusterTurnDeg)
        {
            DockTestPlan plan = new DockTestPlan();
            FakeDockWorld world = plan.World;
            world.RcsAcceleration = rcsAcceleration;
            world.ThrusterTurn = thrusterTurnDeg * Math.PI / 180;
            world.Turn(Up, 30 * Math.PI / 180);
            world.PlacePort(3, 0.5);

            Run run = Fly(plan, 120, ",\"max_speed_mps\":0.5,\"final_speed_mps\":0.1", maxSpeed: 0.5, finalSpeed: 0.1);

            Assert.IsTrue(run.IsCaptured, run.ToString());
            Assert.IsTrue(run.WorstSpeed <= 0.6, run.ToString());
            Assert.IsTrue(run.WorstFinalSpeed <= 0.15, run.ToString());
        }

        private sealed class Run
        {
            public bool IsCaptured;

            /// <summary>Whether the ports have been aligned on the way.</summary>
            public bool IsAligned;
            public double Seconds;

            /// <summary>The worst closing speed before the last stretch, once it has been within the limit.</summary>
            public double WorstSpeed;

            /// <summary>The worst closing speed on the last stretch, once it has been within that limit.</summary>
            public double WorstFinalSpeed;

            /// <summary>The axial distance at which the closing speed first was within the limit.</summary>
            public double SlowedAtAxialM = -1;

            public DockValues Last;

            public override string ToString()
                => "captured " + IsCaptured + " after " + Seconds + " s, worst " + WorstSpeed + "/" + WorstFinalSpeed
                    + ", axial " + Last.AxialDistanceM + ", lateral " + Last.LateralOffsetM + ", angle " + Last.AxisAngleDeg;
        }

        private static Run Fly(DockTestPlan plan, double seconds, string inputs = "", double maxSpeed = 1, double finalSpeed = 0.2)
        {
            FakeDockWorld world = plan.World;
            plan.Submit(inputs);
            Run run = new Run();
            bool isWithin = false;
            bool isWithinFinal = false;
            for (int frame = 0; frame * FakeDockWorld.FrameS < seconds; frame++)
            {
                plan.Frame();
                Assert.IsTrue(plan.IsRunning, "the plan ended: " + plan.Coordinator.LastSummary?["end_detail"]);
                DockValues values = world.Values;
                run.Last = values;
                run.Seconds = frame * FakeDockWorld.FrameS;

                if (values.ClosingSpeedMps <= maxSpeed + 0.1 && !isWithin)
                {
                    isWithin = true;
                    run.SlowedAtAxialM = values.AxialDistanceM;
                }
                if (values.AxialDistanceM > 1)
                {
                    if (isWithin)
                        run.WorstSpeed = Math.Max(run.WorstSpeed, values.ClosingSpeedMps);
                }
                else
                {
                    isWithinFinal |= values.ClosingSpeedMps <= finalSpeed + 0.05;
                    if (isWithinFinal)
                        run.WorstFinalSpeed = Math.Max(run.WorstFinalSpeed, values.ClosingSpeedMps);
                    Assert.IsTrue(isWithinFinal, "too fast on the last stretch: " + values.ClosingSpeedMps);
                }

                run.IsAligned |= values.AxisAngleDeg <= DockLogic.AlignedAngleDeg
                    && values.LateralOffsetM <= DockLogic.AlignedOffsetM;

                double distance = (world.NodePosition - world.TargetPosition).Length;
                if (distance <= CaptureDistanceM && values.AxisAngleDeg <= CaptureAngleDeg
                    && values.RelativeSpeedMps <= CaptureSpeedMps)
                {
                    run.IsCaptured = true;
                    return run;
                }
            }
            return run;
        }
    }
}
