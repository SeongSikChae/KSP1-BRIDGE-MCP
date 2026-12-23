using KspBridge.Mod.Modules.Flight;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System;

namespace KspBridge.Mod.Modules.Target.Tests
{
    [TestClass]
    public sealed class RelativeObservationTests
    {
        /// <summary>The allowed difference of a length or speed (R01-R14).</summary>
        private static void AssertClose(double expected, double actual)
            => Assert.AreEqual(expected, actual, 1e-6 + 1e-9 * Math.Abs(actual));

        /// <summary>The allowed difference of the angle between the axes (R01-R15).</summary>
        private static void AssertAngle(double expected, double actual) => Assert.AreEqual(expected, actual, 0.001);

        private static readonly Pose Own = new Pose(new Vec(10, 20, 30), new Vec(0, 1, 0));

        private static RelativeObservation Observe(Vec targetPosition, Vec ownVelocity, Vec targetVelocity)
            => RelativeObservation.Of(Own, ownVelocity, targetPosition, null, targetVelocity);

        [TestMethod]
        public void Values_AreThoseOfTheRelativePositionAndVelocity()
        {
            RelativeObservation observation = Observe(new Vec(13, 24, 42), new Vec(14, 2203, 4), new Vec(2, 2200, 0));

            AssertClose(13, observation.DistanceM);
            AssertClose(13, observation.RelativeSpeedMps);
            AssertClose(96.0 / 13, observation.ClosingSpeedMps);
            Assert.IsNull(observation.Port);
        }

        [TestMethod]
        [DataRow(1.0, 2.0)]
        [DataRow(-1.0, -2.0)]
        public void ClosingSpeed_IsPositiveOnlyWhileTheyComeCloser(double direction, double expected)
        {
            RelativeObservation observation = Observe(new Vec(110, 20, 30), new Vec(2 * direction, 0, 0), Vec.Zero);

            AssertClose(expected, observation.ClosingSpeedMps);
        }

        [TestMethod]
        public void DistanceZero_HasNoClosingSpeed()
        {
            RelativeObservation observation = Observe(Own.Position, new Vec(3, 4, 0), Vec.Zero);

            AssertClose(0, observation.DistanceM);
            AssertClose(5, observation.RelativeSpeedMps);
            AssertClose(0, observation.ClosingSpeedMps);
        }

        /// <summary>The port is at the origin and faces +z; its axis is not a unit vector.</summary>
        [TestMethod]
        [DataRow(0.0, 0.0, 40.0, 40.0, 0.0)]
        [DataRow(0.0, 0.0, -40.0, -40.0, 0.0)]
        [DataRow(3.0, 4.0, 0.0, 0.0, 5.0)]
        [DataRow(3.0, -4.0, 12.0, 12.0, 5.0)]
        [DataRow(-8.0, 6.0, -7.0, -7.0, 10.0)]
        public void PortOffset_SplitsTheOwnPointAlongAndAcrossThePortAxis(double x, double y, double z, double axial,
            double lateral)
        {
            Pose own = new Pose(new Vec(x, y, z), new Vec(0, 0, -1));

            PortOffset offset = PortOffset.Of(own, new Pose(Vec.Zero, new Vec(0, 0, 3)));

            AssertClose(axial, offset.AxialDistanceM);
            AssertClose(lateral, offset.LateralOffsetM);
        }

        [TestMethod]
        [DataRow(0.0, 0.0, -5.0, 0.0)]
        [DataRow(2.0, 0.0, 0.0, 90.0)]
        [DataRow(0.0, 0.0, 0.5, 180.0)]
        [DataRow(0.0, 1.0, -1.0, 45.0)]
        public void AxisAngle_IsMeasuredFromTheReverseOfThePortAxis(double x, double y, double z, double angle)
        {
            Pose own = new Pose(new Vec(0, 0, 10), new Vec(x, y, z));

            PortOffset offset = PortOffset.Of(own, new Pose(Vec.Zero, new Vec(0, 0, 1)));

            AssertAngle(angle, offset.AxisAngleDeg);
        }

        [TestMethod]
        public void AxesThatFaceEachOtherObliquely_HaveNoAngle()
        {
            Pose own = new Pose(new Vec(1, 1, 1), new Vec(-0.1, -0.2, -0.3));

            PortOffset offset = PortOffset.Of(own, new Pose(Vec.Zero, new Vec(0.1, 0.2, 0.3)));

            AssertAngle(0, offset.AxisAngleDeg);
        }

        [TestMethod]
        public void AbsoluteVelocity_AddsEveryOrbitVelocityOfTheChain()
        {
            Vec velocity = RelativeObservation.AbsoluteVelocity(new[]
            {
                new Vec(1, 2, 3), new Vec(500, 0, -20), new Vec(0, 9000, 0),
            });

            AssertClose(501, velocity.X);
            AssertClose(9002, velocity.Y);
            AssertClose(-17, velocity.Z);
        }

        [TestMethod]
        public void AbsoluteVelocity_OfTheRootBodyIsZero()
        {
            Vec velocity = RelativeObservation.AbsoluteVelocity(new Vec[0]);

            AssertClose(0, velocity.Length);
        }
    }
}
