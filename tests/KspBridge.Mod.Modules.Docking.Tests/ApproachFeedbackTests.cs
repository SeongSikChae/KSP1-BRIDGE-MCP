using KspBridge.Mod.Modules.Flight;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Docking.Tests
{
    /// <summary>
    /// The step run closed loop: the point-mass vessel of <see cref="FakeApproachWorld"/> moves with what the step writes, and
    /// turns no faster than the attitude law asks for.
    /// </summary>
    [TestClass]
    public sealed class ApproachFeedbackTests
    {
        private const int MaxFrames = 60000;   // 20 minutes of game time

        private const double DistanceM = 50;

        private ApproachTestPlan plan;
        private double minDistance;
        private readonly List<double> closingSpeeds = new List<double>();

        private FakeApproachWorld World => plan.World;

        [TestInitialize]
        public void Init() => plan = new ApproachTestPlan();

        [TestMethod]
        [DataRow(false, 0.0, 200.0, 0.0, 0.0, 0.0)]
        [DataRow(true, 0.0, 200.0, 0.0, 0.0, 0.0)]
        [DataRow(false, 100.0, 150.0, -60.0, 1.0, 0.5)]
        [DataRow(true, 100.0, 150.0, -60.0, 1.0, 0.5)]
        [DataRow(false, 0.0, -2000.0, 0.0, 0.0, 0.0)]
        [DataRow(true, 80.0, -20.0, 10.0, 0.0, -1.0)]
        public void Completes_AtTheArrivalPoint_AndStopped(bool isPort, double x, double y, double z, double vx, double vy)
        {
            Place(isPort, new Vec(x, y, z), new Vec(vx, vy, 0));

            Run("\"max_speed_mps\":5");

            AssertCompletedAtArrival(isPort);
        }

        [TestMethod]
        [DataRow(false)]
        [DataRow(true)]
        public void Completes_WhenTheThrustAxisIsAcrossTheNose(bool isPort)
        {
            World.ThrustLocal = new Vec(1, 0, 0);
            Place(isPort, new Vec(30, 220, 40), new Vec(0, 0, 0.8));

            Run();

            AssertCompletedAtArrival(isPort);
        }

        [TestMethod]
        [DataRow(false, 10.0, 1.0)]
        [DataRow(true, 10.0, 1.0)]
        [DataRow(false, 10.0, 0.05)]
        [DataRow(false, 200.0, 5.0)]
        public void Completes_WithOtherEnginesAndTurnRates(bool isPort, double accelerationMps2, double torquePerInertia)
        {
            World.ThrustKn = accelerationMps2 * World.MassT;
            World.Torque = torquePerInertia * World.Inertia;
            Place(isPort, new Vec(0, 300, 0), Vec.Zero);

            Run();

            AssertCompletedAtArrival(isPort);
        }

        [TestMethod]
        [DataRow(false, 2.0, 0.0)]
        [DataRow(true, 2.0, 0.0)]
        [DataRow(false, 2.0, 2.0)]
        [DataRow(false, 5.0, 0.0)]
        public void ClosingSpeed_StaysWithinTheLimit(bool isPort, double limit, double startSpeed)
        {
            Place(isPort, new Vec(0, 600, 0), new Vec(0, startSpeed, 0));

            Run("\"max_speed_mps\":" + limit.ToString(System.Globalization.CultureInfo.InvariantCulture));

            foreach (double closing in closingSpeeds)
                Assert.IsTrue(closing <= limit + 0.5, "closing speed " + closing);
        }

        [TestMethod]
        [DataRow(false)]
        [DataRow(true)]
        public void ClosingSpeed_StartedAboveTheLimit_ComesDown_AndStaysDown(bool isPort)
        {
            Place(isPort, new Vec(0, 400, 0), new Vec(0, 3, 0));

            Run("\"max_speed_mps\":1");

            int down = closingSpeeds.FindIndex(closing => closing <= 1.5);
            Assert.IsTrue(down >= 0, "never slowed down");
            for (int i = down; i < closingSpeeds.Count; i++)
                Assert.IsTrue(closingSpeeds[i] <= 1.5, "closing speed " + closingSpeeds[i] + " at frame " + i);
            AssertCompletedAtArrival(isPort);
        }

        private void Place(bool isPort, Vec target, Vec velocity)
        {
            World.TargetPosition = target;
            World.Velocity = velocity;
            World.PortAxis = isPort ? new Vec(0, -1, 0) : (Vec?)null;
        }

        private void Run(string inputs = "")
        {
            plan.Submit(inputs);
            minDistance = double.PositiveInfinity;
            for (int frame = 0; frame < MaxFrames && !plan.IsApproachOver; frame++)
            {
                minDistance = Math.Min(minDistance, World.Distance);
                closingSpeeds.Add(World.ClosingSpeed);
                plan.Frame();
            }
        }

        private void AssertCompletedAtArrival(bool isPort)
        {
            Assert.AreEqual(1, plan.Recorded("approach_completed").Count,
                "distance " + World.Distance + ", relative speed " + World.RelativeSpeed);
            Dictionary<string, object> data = (Dictionary<string, object>)plan.Recorded("approach_completed")[0]["data"];
            Assert.AreEqual(minDistance, (double)data["min_distance_m"], 1e-9);
            // The throttle is 0 since the completing frame, so the vessel has only drifted for that frame.
            Assert.IsTrue((double)data["relative_speed_mps"] <= 0.5);
            double drift = World.RelativeSpeed * FakeApproachWorld.FrameS;
            if (isPort)
            {
                Vec arrival = World.TargetPosition + new Vec(0, -DistanceM, 0);
                Assert.IsTrue((arrival - World.Position).Length <= 0.1 * DistanceM + drift);
            }
            else
            {
                Assert.IsTrue((double)data["distance_m"] <= DistanceM);
                Assert.IsTrue((double)data["min_distance_m"] > 0.5 * DistanceM, "came too close: " + data["min_distance_m"]);
            }
        }
    }
}
