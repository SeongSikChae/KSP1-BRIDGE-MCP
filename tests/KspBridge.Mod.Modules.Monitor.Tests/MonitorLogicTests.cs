using KspBridge.Mod.Core;
using KspBridge.Mod.Modules.Flight;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System;
using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Modules.Monitor.Tests
{
    [TestClass]
    public sealed class MonitorLogicTests
    {
        // 0.125 is exact in binary, so the 0.5 s and 1 s limits do not wobble with floating point.
        private const double Step = 0.125;

        private static readonly Func<string, bool> AllOn = key => true;
        private static readonly Func<string, bool> AllOff = key => false;

        /// <summary>A part with an internal limit of 1000 and no skin limit, so the ratio is the temperature / 1000.</summary>
        private static PartTemperatures Part(uint id, string name, double temperature)
            => new PartTemperatures(id, name, temperature, 1000, 0, -1);

        private static MonitorFrame Frame(double ut, IReadOnlyList<PartTemperatures> parts = null, double rateDps = 0, double? aoaDeg = null,
            double qKpa = 0, double thrustKn = 0, bool onRails = false)
            => new MonitorFrame(ut, onRails, parts ?? new PartTemperatures[0], rateDps, aoaDeg, qKpa, thrustKn);

        private static MonitorFrame Hot(double ut, double temperature, double rateDps = 0)
            => Frame(ut, new[] { Part(1, "a", temperature) }, rateDps);

        private static MonitorFrame Flipping(double ut, double aoaDeg = 40)
            => Frame(ut, aoaDeg: aoaDeg, qKpa: 5, thrustKn: 10);

        private static string Describe(MonitorVerdict verdict)
            => string.Join(", ", verdict.Events.Select(e => e.Type + "/" + e.Data["phase"]));

        private static void AssertEvent(MonitorVerdict verdict, string type, string phase)
        {
            Assert.AreEqual(1, verdict.Events.Count, Describe(verdict));
            Assert.AreEqual(type, verdict.Events[0].Type);
            Assert.AreEqual(phase, verdict.Events[0].Data["phase"]);
        }

        private static void AssertNothing(MonitorVerdict verdict, string message = "")
        {
            Assert.AreEqual(0, verdict.Events.Count, message + " " + Describe(verdict));
            Assert.IsNull(verdict.Trip, message);
        }

        [TestMethod]
        public void PartWithoutLimits_NeverRaisesOverheat()
        {
            MonitorLogic logic = new MonitorLogic();
            PartTemperatures noLimits = new PartTemperatures(1, "a", 99999, 0, 99999, 0);

            AssertNothing(logic.Judge(Frame(100, new[] { noLimits }), AllOn));
        }

        [TestMethod]
        public void OverheatWarning_EntersOnceAtThreshold()
        {
            MonitorLogic logic = new MonitorLogic();

            AssertNothing(logic.Judge(Hot(100, 790), AllOn), "0.79");

            MonitorVerdict entered = logic.Judge(Hot(100.125, 800), AllOn);
            AssertEvent(entered, MonitorLogic.OverheatWarning, "enter");
            Dictionary<string, object> data = entered.Events[0].Data;
            Assert.AreEqual("a", data["part"]);
            Assert.AreEqual(1u, data["part_id"]);
            Assert.AreEqual(0.8, data["ratio"]);
            Assert.AreEqual("internal", data["side"]);

            AssertNothing(logic.Judge(Hot(100.25, 850), AllOn), "0.85");
            AssertNothing(logic.Judge(Hot(100.375, 780), AllOn), "0.78");
        }

        [TestMethod]
        public void OverheatWarning_EachPartOnTheSameFrame()
        {
            MonitorLogic logic = new MonitorLogic();
            PartTemperatures[] parts = { Part(1, "a", 800), Part(2, "b", 900), Part(3, "c", 810) };

            MonitorVerdict verdict = logic.Judge(Frame(100, parts), AllOn);

            Assert.AreEqual(3, verdict.Events.Count, Describe(verdict));
            Assert.IsTrue(verdict.Events.All(e => e.Type == MonitorLogic.OverheatWarning && (string)e.Data["phase"] == "enter"));
            CollectionAssert.AreEquivalent(new object[] { 1u, 2u, 3u }, verdict.Events.Select(e => e.Data["part_id"]).ToArray());
        }

        [TestMethod]
        public void OverheatWarning_ExitsBelowItsExitValue()
        {
            MonitorLogic logic = new MonitorLogic();
            AssertEvent(logic.Judge(Hot(100, 800), AllOn), MonitorLogic.OverheatWarning, "enter");

            AssertNothing(logic.Judge(Hot(100.125, 790), AllOn), "0.79");
            AssertNothing(logic.Judge(Hot(100.25, 780), AllOn), "0.78");
            AssertEvent(logic.Judge(Hot(100.375, 779.9), AllOn), MonitorLogic.OverheatWarning, "exit");
            AssertNothing(logic.Judge(Hot(100.5, 700), AllOn), "0.7");
        }

        [TestMethod]
        public void OverheatCritical_IsRecordedWithAbortOff()
        {
            MonitorLogic logic = new MonitorLogic();

            MonitorVerdict verdict = logic.Judge(Hot(100, 950), AllOff);

            Assert.AreEqual(2, verdict.Events.Count, Describe(verdict));
            Assert.AreEqual(MonitorLogic.OverheatWarning, verdict.Events[0].Type);
            Assert.AreEqual(MonitorLogic.OverheatCritical, verdict.Events[1].Type);
            Assert.AreEqual("enter", verdict.Events[1].Data["phase"]);
            Assert.IsNull(verdict.Trip);
        }

        [TestMethod]
        public void OverheatCritical_ExitsBelowItsExitValue()
        {
            MonitorLogic logic = new MonitorLogic();
            logic.Judge(Hot(100, 950), AllOff);

            AssertNothing(logic.Judge(Hot(100.125, 940), AllOff), "0.94");
            AssertNothing(logic.Judge(Hot(100.25, 930), AllOff), "0.93");
            AssertEvent(logic.Judge(Hot(100.375, 929.9), AllOff), MonitorLogic.OverheatCritical, "exit");
        }

        [TestMethod]
        public void OverheatAbort_TripsOnTheEnterFrame()
        {
            MonitorLogic logic = new MonitorLogic();
            Func<string, bool> overheatOnly = key => key == "overheat";

            Assert.IsNull(logic.Judge(Hot(100, 949), overheatOnly).Trip);

            GuardTrip trip = logic.Judge(Hot(100.125, 950), overheatOnly).Trip;

            Assert.IsNotNull(trip);
            Assert.AreEqual("overheat", trip.Reason);
        }

        [TestMethod]
        public void OverheatAbort_DetailHasTheHottestEnteringPart()
        {
            MonitorLogic logic = new MonitorLogic();
            PartTemperatures a = Part(1, "a", 960);
            PartTemperatures b = new PartTemperatures(2, "b", 100, 1000, 970, 1000);

            MonitorVerdict verdict = logic.Judge(Frame(100, new[] { a, b }), key => key == "overheat");

            Assert.IsNotNull(verdict.Trip);
            Assert.AreEqual("overheat", verdict.Trip.Reason);
            Assert.AreEqual("part b (part_id 2) temperature ratio 0.97 (skin)", verdict.Trip.Detail);
            Assert.AreEqual(2, verdict.Events.Count(e => e.Type == MonitorLogic.OverheatCritical));
        }

        [TestMethod]
        public void Tumble_EntersAfterHalfASecond()
        {
            MonitorLogic logic = new MonitorLogic();
            for (int i = 0; i < 4; i++)
                AssertNothing(logic.Judge(Hot(100 + i * Step, 0, 90), AllOn), "frame " + i);

            MonitorVerdict entered = logic.Judge(Hot(100.5, 0, 90), AllOn);

            AssertEvent(entered, MonitorLogic.TumbleWarning, "enter");
            Assert.AreEqual(90.0, entered.Events[0].Data["angular_rate_dps"]);

            MonitorLogic broken = new MonitorLogic();
            for (int i = 0; i < 3; i++)
                broken.Judge(Hot(100 + i * Step, 0, 95), AllOn);
            AssertNothing(broken.Judge(Hot(100.375, 0, 89.9), AllOn));
            for (int i = 4; i < 8; i++)
                AssertNothing(broken.Judge(Hot(100 + i * Step, 0, 95), AllOn), "frame " + i);
            AssertEvent(broken.Judge(Hot(101, 0, 95), AllOn), MonitorLogic.TumbleWarning, "enter");
        }

        [TestMethod]
        public void Tumble_CountsGameTimeNotFrames()
        {
            MonitorLogic logic = new MonitorLogic();

            AssertNothing(logic.Judge(Hot(100, 0, 90), AllOn));
            AssertNothing(logic.Judge(Hot(100.25, 0, 90), AllOn));
            AssertEvent(logic.Judge(Hot(100.5, 0, 90), AllOn), MonitorLogic.TumbleWarning, "enter");
        }

        [TestMethod]
        public void Tumble_ExitsAfterHalfASecondBelow()
        {
            MonitorLogic logic = new MonitorLogic();
            for (int i = 0; i <= 4; i++)
                logic.Judge(Hot(100 + i * Step, 0, 90), AllOn);

            for (int i = 0; i < 4; i++)
                AssertNothing(logic.Judge(Hot(100.625 + i * Step, 0, 89.9), AllOn), "below " + i);
            AssertNothing(logic.Judge(Hot(101.125, 0, 90), AllOn), "back above");
            for (int i = 0; i < 4; i++)
                AssertNothing(logic.Judge(Hot(101.25 + i * Step, 0, 89.9), AllOn), "below again " + i);

            AssertEvent(logic.Judge(Hot(101.75, 0, 89.9), AllOn), MonitorLogic.TumbleWarning, "exit");
        }

        [TestMethod]
        public void TumbleAbort_FollowsTheKey()
        {
            GuardTrip on = TumbleTrip(key => key == "tumble");
            GuardTrip off = TumbleTrip(key => false);

            Assert.IsNotNull(on);
            Assert.AreEqual("tumble", on.Reason);
            StringAssert.Contains(on.Detail, "90");
            Assert.IsNull(off);
        }

        private static GuardTrip TumbleTrip(Func<string, bool> enabled)
        {
            MonitorLogic logic = new MonitorLogic();
            MonitorVerdict last = default;
            for (int i = 0; i <= 4; i++)
                last = logic.Judge(Hot(100 + i * Step, 0, 90), enabled);
            return last.Trip;
        }

        [TestMethod]
        public void Flip_EntersAfterOneSecond()
        {
            MonitorLogic logic = new MonitorLogic();
            MonitorFrame Judged(double ut) => Frame(ut, aoaDeg: 30, qKpa: 2, thrustKn: 10);
            for (int i = 0; i < 8; i++)
                AssertNothing(logic.Judge(Judged(100 + i * Step), AllOn), "frame " + i);

            MonitorVerdict entered = logic.Judge(Judged(101), AllOn);

            AssertEvent(entered, MonitorLogic.FlipWarning, "enter");
            Dictionary<string, object> data = entered.Events[0].Data;
            Assert.AreEqual(30.0, data["aoa_deg"]);
            Assert.AreEqual(2.0, data["q_kpa"]);
            Assert.AreEqual(10.0, data["thrust_kn"]);
        }

        [TestMethod]
        public void Flip_RestartsOnAnUnjudgedFrame()
        {
            Func<double, MonitorFrame>[] unjudged =
            {
                ut => Frame(ut, aoaDeg: 40, qKpa: 5, thrustKn: 0),
                ut => Frame(ut, aoaDeg: 40, qKpa: 1.999, thrustKn: 10),
                ut => Frame(ut, aoaDeg: null, qKpa: 5, thrustKn: 10),
            };
            foreach (Func<double, MonitorFrame> gap in unjudged)
            {
                MonitorLogic logic = new MonitorLogic();
                for (int i = 0; i <= 13; i++)
                {
                    double ut = 100 + i * Step;
                    MonitorFrame frame = i == 4 ? gap(ut) : Flipping(ut);
                    MonitorVerdict verdict = logic.Judge(frame, AllOn);
                    if (i < 13)
                        AssertNothing(verdict, "frame " + i);
                    else
                        AssertEvent(verdict, MonitorLogic.FlipWarning, "enter");
                }
            }
        }

        [TestMethod]
        public void Flip_ExitsAfterOneSecondOfLowOrUnjudgedFrames()
        {
            foreach (bool aoaPresent in new[] { true, false })
            {
                MonitorLogic logic = new MonitorLogic();
                for (int i = 0; i <= 8; i++)
                    logic.Judge(Flipping(100 + i * Step), AllOn);

                for (int i = 0; i < 8; i++)
                {
                    double ut = 101.125 + i * Step;
                    MonitorFrame frame = i % 2 == 0 ? Frame(ut, aoaDeg: 10, qKpa: 5, thrustKn: 0) : Flipping(ut, 10);
                    AssertNothing(logic.Judge(frame, AllOn), "frame " + i);
                }

                MonitorVerdict exited = logic.Judge(Frame(102.125, aoaDeg: aoaPresent ? 10 : (double?)null, qKpa: 5, thrustKn: 0), AllOn);

                AssertEvent(exited, MonitorLogic.FlipWarning, "exit");
                Assert.AreEqual(aoaPresent ? (object)10.0 : null, exited.Events[0].Data["aoa_deg"]);
            }
        }

        [TestMethod]
        public void FlipAbort_FollowsTheKey()
        {
            GuardTrip on = FlipTrip(key => key == "flip");
            GuardTrip off = FlipTrip(key => false);

            Assert.IsNotNull(on);
            Assert.AreEqual("flip", on.Reason);
            Assert.AreEqual("angle of attack 40 deg, dynamic pressure 5 kPa, thrust 10 kN", on.Detail);
            Assert.IsNull(off);
        }

        private static GuardTrip FlipTrip(Func<string, bool> enabled)
        {
            MonitorLogic logic = new MonitorLogic();
            MonitorVerdict last = default;
            for (int i = 0; i <= 8; i++)
                last = logic.Judge(Flipping(100 + i * Step), enabled);
            return last.Trip;
        }

        [TestMethod]
        public void SameFrameTrips_FollowTheOrder()
        {
            Assert.AreEqual("overheat", SameFrameTrip(AllOn).Trip.Reason);

            MonitorVerdict withoutOverheat = SameFrameTrip(key => key != "overheat");

            Assert.AreEqual("tumble", withoutOverheat.Trip.Reason);
        }

        /// <summary>Flipping from 100 s, tumbling from 100.5 s and an overheating part only on the frame at 101 s: all three enter there.</summary>
        private static MonitorVerdict SameFrameTrip(Func<string, bool> enabled)
        {
            MonitorLogic logic = new MonitorLogic();
            MonitorVerdict last = default;
            for (int i = 0; i <= 8; i++)
            {
                double ut = 100 + i * Step;
                bool last8 = i == 8;
                PartTemperatures[] parts = { Part(1, "a", last8 ? 960 : 0) };
                last = logic.Judge(Frame(ut, parts, i >= 4 ? 100 : 0, 40, 5, 10), enabled);
            }
            Assert.AreEqual(4, last.Events.Count, Describe(last));
            Assert.IsTrue(last.Events.Any(e => e.Type == MonitorLogic.OverheatCritical));
            Assert.IsTrue(last.Events.Any(e => e.Type == MonitorLogic.TumbleWarning));
            Assert.IsTrue(last.Events.Any(e => e.Type == MonitorLogic.FlipWarning));
            return last;
        }

        [TestMethod]
        public void Rails_ForgetsStatesWithoutExit()
        {
            MonitorLogic logic = new MonitorLogic();
            for (int i = 0; i <= 4; i++)
                logic.Judge(Hot(100 + i * Step, 850, 95), AllOn);

            AssertNothing(logic.Judge(Frame(101, new[] { Part(1, "a", 990) }, 200, onRails: true), AllOn), "on rails");

            AssertEvent(logic.Judge(Hot(102, 850, 200), AllOn), MonitorLogic.OverheatWarning, "enter");
            for (int i = 1; i < 4; i++)
                AssertNothing(logic.Judge(Hot(102 + i * Step, 850, 200), AllOn), "frame " + i);
            AssertEvent(logic.Judge(Hot(102.5, 850, 200), AllOn), MonitorLogic.TumbleWarning, "enter");
        }

        [TestMethod]
        public void DetachedPart_ForgetsItsStateWithoutExit()
        {
            MonitorLogic logic = new MonitorLogic();
            AssertEvent(logic.Judge(Hot(100, 850), AllOn), MonitorLogic.OverheatWarning, "enter");

            AssertNothing(logic.Judge(Frame(100.125), AllOn), "part gone");

            AssertEvent(logic.Judge(Hot(100.25, 850), AllOn), MonitorLogic.OverheatWarning, "enter");
        }

        [TestMethod]
        public void Reset_ForgetsEverythingWithoutExit()
        {
            MonitorLogic logic = new MonitorLogic();
            for (int i = 0; i <= 4; i++)
                logic.Judge(Hot(100 + i * Step, 850, 95), AllOn);

            logic.Reset();

            AssertNothing(logic.Judge(Hot(101, 500, 0), AllOn));
        }

        [TestMethod]
        public void NoVesselFrame_RestartsTheTimers()
        {
            MonitorLogic logic = new MonitorLogic();
            for (int i = 0; i < 4; i++)
                logic.Judge(Hot(100 + i * Step, 0, 95), AllOn);

            AssertNothing(logic.Judge(null, AllOn), "no vessel");

            for (int i = 0; i < 4; i++)
                AssertNothing(logic.Judge(Hot(100.625 + i * Step, 0, 95), AllOn), "frame " + i);
            AssertEvent(logic.Judge(Hot(101.125, 0, 95), AllOn), MonitorLogic.TumbleWarning, "enter");
        }

        [TestMethod]
        public void SameFrameTwice_RecordsOnce()
        {
            MonitorLogic logic = new MonitorLogic();
            for (int i = 0; i < 4; i++)
                logic.Judge(Hot(100 + i * Step, 800, 90), AllOn);
            MonitorFrame frame = Hot(100.5, 800, 90);

            MonitorVerdict first = logic.Judge(frame, AllOn);
            MonitorVerdict second = logic.Judge(frame, AllOn);

            AssertEvent(first, MonitorLogic.TumbleWarning, "enter");
            AssertNothing(second, "second call");

            MonitorLogic fresh = new MonitorLogic();
            MonitorFrame hot = Hot(100, 800);
            AssertEvent(fresh.Judge(hot, AllOn), MonitorLogic.OverheatWarning, "enter");
            AssertNothing(fresh.Judge(hot, AllOn), "second call");
        }
    }
}
