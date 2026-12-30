using KspBridge.Mod.Core;
using KspBridge.Mod.Modules.Control;
using KspBridge.Mod.Modules.Maneuver;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System;
using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Modules.Warp.Tests
{
    [TestClass]
    public sealed class FreeWarpServiceTests
    {
        private const double Ut = 1000;

        private FakeWarpGame game;
        private CountingGame counted;
        private TranslationStatus translation;
        private FreeWarpService service;
        private bool notReady;
        private bool planRunning;
        private bool translating;

        [TestInitialize]
        public void Reset()
        {
            game = new FakeWarpGame();
            counted = new CountingGame(game);
            translation = new TranslationStatus();
            notReady = false;
            planRunning = false;
            translating = false;
            translation.Provide(_ => translating);
            FreeControlEntry entry = new FreeControlEntry(
                () => notReady ? throw BridgeException.NotReady("not in flight") : null,
                () => planRunning);
            service = new FreeWarpService(entry, counted, _ => { }, translation, () => Ut);
        }

        private static Dictionary<string, object> Args(double rate, string mode = null)
        {
            Dictionary<string, object> args = new Dictionary<string, object> { ["rate"] = rate };
            if (mode != null)
                args["mode"] = mode;
            return args;
        }

        private Dictionary<string, object> Call(double rate, string mode = null) => service.Set(Args(rate, mode));

        private void StartRails(int index)
        {
            game.RailsMode = true;
            game.Index = index;
            game.Rate = game.RailsRates[index];
            game.TargetRate = game.Rate;
        }

        private void StartPhysics(int index, double rate, double? target = null)
        {
            game.RailsMode = false;
            game.Index = index;
            game.Rate = rate;
            game.TargetRate = target ?? game.PhysicsRates[index];
        }

        private static void AssertResponse(Dictionary<string, object> response, double rate, string mode, double requested, string note = "")
        {
            Assert.AreEqual(rate, (double)response["rate"], note);
            Assert.AreEqual(mode, (string)response["mode"], note);
            Assert.AreEqual(requested, (double)response["requested_rate"], note);
        }

        private static void AssertBadRequest(Action call)
        {
            BridgeException error = Assert.ThrowsExactly<BridgeException>(call);
            Assert.AreEqual("bad_request", error.Code);
        }

        private void AssertNothingTouched()
        {
            Assert.AreEqual(0, counted.Touches, "the game was read or written");
            Assert.AreEqual(0, game.Order.Count);
            Assert.AreEqual(0, game.Calls.Count);
        }

        // ---- choosing a step (R01-R17, R01-R19)

        [TestMethod]
        public void Rails_SetsTheHighestStepNotAboveTheRequest()
        {
            (double Request, double Step)[] cases = { (60, 50), (100, 100), (5, 5), (1.5, 1), (1e9, 100000) };
            foreach (int start in new[] { 0, 2 })
            {
                foreach (string mode in new string[] { null, "rails" })
                {
                    foreach ((double request, double step) in cases)
                    {
                        Reset();
                        StartRails(start);
                        string note = "start " + start + " rate " + request + " mode " + (mode ?? "omitted");

                        Dictionary<string, object> response = Call(request, mode);
                        game.RunLateUpdate();

                        AssertResponse(response, step, step == 1 ? "none" : "rails", request, note);
                        Assert.AreEqual(Array.IndexOf(game.RailsRates.ToArray(), (float)step), game.Index, note);
                        if (step > 1)
                            Assert.IsTrue(game.RailsMode, note);
                    }
                }
            }
        }

        [TestMethod]
        public void Rails_AllowedLimit_CapsTheStep()
        {
            foreach (int start in new[] { 0, 5 })
            {
                foreach (double request in new[] { 1000.0, 100000.0 })
                {
                    Reset();
                    StartRails(start);
                    game.AltitudeLimit = 2;

                    Dictionary<string, object> response = Call(request);
                    game.RunLateUpdate();

                    AssertResponse(response, 10, "rails", request, "start " + start + " rate " + request);
                    Assert.AreEqual(2, game.Index);
                }
            }
        }

        [TestMethod]
        public void Rails_NotAllowedByTheGameSettings_SetsRateOne()
        {
            foreach (int start in new[] { 0, 5 })
            {
                foreach (double request in new[] { 1000.0, 100000.0 })
                {
                    Reset();
                    StartRails(start);
                    game.RailsAllowed = false;

                    Dictionary<string, object> response = Call(request);
                    game.RunLateUpdate();

                    AssertResponse(response, 1, "none", request, "start " + start + " rate " + request);
                    Assert.AreEqual(0, game.Index);
                    Assert.AreEqual(1.0, game.Rate);
                    Assert.AreEqual(0, game.LateHooked);
                }
            }
        }

        [TestMethod]
        public void Physics_SetsTheHighestStepNotAboveTheRequest()
        {
            (double Request, double Step)[] cases = { (3.5, 3), (4, 4), (1.9, 1), (100, 4) };
            foreach (int railsStart in new[] { 0, 3 })
            {
                foreach ((double request, double step) in cases)
                {
                    Reset();
                    StartRails(railsStart);
                    string note = "rails start " + railsStart + " rate " + request;

                    Dictionary<string, object> response = Call(request, "physics");
                    game.RunLateUpdate();

                    AssertResponse(response, step, step == 1 ? "none" : "physics", request, note);
                    Assert.AreEqual((int)step - 1, game.Index, note);
                    if (step > 1)
                        Assert.IsFalse(game.RailsMode, note);
                }
            }
        }

        [TestMethod]
        public void Physics_NotAllowedByTheGameSettings_SetsRateOne()
        {
            PhysicsNotAllowed(0);
            PhysicsNotAllowed(3);
        }

        private void PhysicsNotAllowed(int railsStart)
        {
            Reset();
            StartRails(railsStart);
            game.PhysicsAllowed = false;

            Dictionary<string, object> response = Call(4, "physics");
            game.RunLateUpdate();

            AssertResponse(response, 1, "none", 4, "rails start " + railsStart);
            Assert.AreEqual(0, game.Index);
            Assert.AreEqual(1.0, game.Rate);
        }

        [TestMethod]
        public void OtherMode_IsLoweredToRateOneAtOnceThenSet()
        {
            StartRails(3);

            Call(4, "physics");

            CollectionAssert.AreEqual(
                new[] { "SetRate:0:True", "CancelAutoWarp", "SetMode:False", "SetRate:3:False" },
                game.Order);
            Assert.IsFalse(game.RailsMode);
        }

        [TestMethod]
        public void OtherMode_PhysicsToRails_RaisesAtLateUpdateAfterTheModeChange()
        {
            StartPhysics(3, 2.5, 4);

            Call(100);

            CollectionAssert.AreEqual(new[] { "SetRate:0:True", "RailsLimit:4", "CancelAutoWarp", "SetMode:True" }, game.Order);
            Assert.AreEqual(1, game.LateHooked);

            game.RunLateUpdate();

            Assert.AreEqual("SetRate:4:True", game.Order.Last());
            Assert.AreEqual(4, game.Index);
            Assert.IsTrue(game.RailsMode);
            Assert.AreEqual(0, game.LateHooked);
        }

        [TestMethod]
        public void SameMode_RaiseDuringAChangeOfTheRate_IsNotWaitedFor()
        {
            StartRails(2);
            game.Rate = 7;

            Dictionary<string, object> response = Call(100);

            AssertResponse(response, 100, "rails", 100);
            Assert.AreEqual(4, game.Index);
            Assert.AreEqual(0, game.LateHooked);
        }

        // ---- releasing (R01-R18, R01-R19)

        [TestMethod]
        public void RateOne_ReleasesAtOnceFromEveryStateWhateverTheMode()
        {
            foreach (string mode in new string[] { null, "rails", "physics" })
            {
                for (int state = 0; state < 3; state++)
                {
                    Reset();
                    string note = "mode " + (mode ?? "omitted") + " state " + state;
                    if (state == 0)
                    {
                        StartRails(4);
                    }
                    else if (state == 1)
                    {
                        StartPhysics(3, 2.5, 4);
                    }
                    else
                    {
                        StartRails(0);
                        Call(100);
                        Assert.AreEqual(1, game.LateHooked, note);
                    }

                    Dictionary<string, object> response = Call(1, mode);

                    Assert.AreEqual(1.0, game.Rate, note);
                    Assert.AreEqual(0, game.Index, note);
                    game.RunLateUpdate();
                    Assert.AreEqual(0, game.Index, note);
                    Assert.AreEqual(0, game.LateHooked, note);
                    AssertResponse(response, 1, "none", 1, note);
                }
            }
        }

        [TestMethod]
        public void RateOne_WithNoWarp_SetsNothing()
        {
            Dictionary<string, object> response = Call(1);

            AssertResponse(response, 1, "none", 1);
            CollectionAssert.AreEqual(new[] { "CancelAutoWarp" }, game.Order);
        }

        // ---- a call waiting for the LateUpdate (D01_03)

        [TestMethod]
        public void Pending_ASecondRailsCall_ChangesTheIndexOnly()
        {
            Call(100);
            Call(50);

            Assert.AreEqual(1, game.LateAdds);
            game.RunLateUpdate();
            Assert.AreEqual(3, game.Index);
            Assert.AreEqual(0, game.LateHooked);
        }

        [TestMethod]
        public void Pending_APhysicsCall_DropsIt()
        {
            Call(100);

            Call(3, "physics");
            game.RunLateUpdate();

            Assert.AreEqual(0, game.LateHooked);
            Assert.AreEqual(2, game.Index);
            Assert.IsFalse(game.RailsMode);
        }

        [TestMethod]
        public void Pending_DropPending_ForgetsIt()
        {
            Call(100);

            service.DropPending();
            game.RunLateUpdate();

            Assert.AreEqual(0, game.LateHooked);
            Assert.AreEqual(0, game.Index);
        }

        [TestMethod]
        public void Pending_WhileTheGameOverridesTheOrbit_IsAskedAgainLater()
        {
            Call(100);
            game.OverrideOrbit = true;

            game.RunLateUpdate();
            Assert.AreEqual(0, game.Index);
            Assert.AreEqual(1, game.LateHooked);

            game.OverrideOrbit = false;
            game.RunLateUpdate();
            Assert.AreEqual(4, game.Index);
        }

        // ---- refusing (R01-R22, R01-R23, R01-R24)

        [TestMethod]
        public void NotReady_WinsOverEveryOtherRefusalAndTouchesNothing()
        {
            notReady = true;
            planRunning = true;
            translating = true;
            game.AutoWarp = true;
            Dictionary<string, object>[] inputs =
            {
                Args(100),
                Args(1),
                Args(100, "physics"),
                new Dictionary<string, object>(),
                Args(0.5),
                new Dictionary<string, object> { ["rate"] = "100" },
                Args(100, "warp"),
            };

            foreach (Dictionary<string, object> input in inputs)
            {
                BridgeException error = Assert.ThrowsExactly<BridgeException>(() => service.Set(input));
                Assert.AreEqual("not_ready", error.Code);
            }

            AssertNothingTouched();
            Assert.IsTrue(game.AutoWarp);
        }

        [TestMethod]
        public void PlanRunning_IsBadRequestAndChangesNothing()
        {
            foreach (bool pending in new[] { false, true })
            {
                Reset();
                if (pending)
                    Call(100);
                int callsBefore = game.Calls.Count;
                int orderBefore = game.Order.Count;
                planRunning = true;
                game.AutoWarp = true;
                counted.Touches = 0;

                AssertBadRequest(() => Call(100));
                AssertBadRequest(() => Call(1));
                AssertBadRequest(() => Call(2, "physics"));

                Assert.AreEqual(0, counted.Touches, "pending " + pending);
                Assert.AreEqual(callsBefore, game.Calls.Count);
                Assert.AreEqual(orderBefore, game.Order.Count);
                Assert.IsTrue(game.AutoWarp);
                game.RunLateUpdate();
                Assert.AreEqual(pending ? 4 : 0, game.Index, "pending " + pending);
            }
        }

        [TestMethod]
        public void Translating_RailsAboveOne_IsBadRequestAndChangesNothing()
        {
            foreach (bool pending in new[] { false, true })
            {
                Reset();
                if (pending)
                    Call(50);
                int callsBefore = game.Calls.Count;
                int orderBefore = game.Order.Count;
                translating = true;
                game.AutoWarp = true;
                counted.Touches = 0;

                AssertBadRequest(() => Call(100));
                AssertBadRequest(() => Call(100, "rails"));
                AssertBadRequest(() => Call(1.5));

                Assert.AreEqual(0, counted.Touches, "pending " + pending);
                Assert.AreEqual(callsBefore, game.Calls.Count);
                Assert.AreEqual(orderBefore, game.Order.Count);
                Assert.IsTrue(game.AutoWarp);
                game.RunLateUpdate();
                Assert.AreEqual(pending ? 3 : 0, game.Index, "pending " + pending);
            }
        }

        [TestMethod]
        public void Translating_PhysicsAndReleaseAreAccepted()
        {
            translating = true;

            AssertResponse(Call(2, "physics"), 2, "physics", 2);
            AssertResponse(Call(1), 1, "none", 1);
        }

        [TestMethod]
        public void NotTranslating_TheSameRailsCallIsAccepted()
        {
            translating = true;
            AssertBadRequest(() => Call(100));
            translating = false;

            AssertResponse(Call(100), 100, "rails", 100);
        }

        [TestMethod]
        public void BadInput_IsBadRequestAndChangesNothing()
        {
            game.AutoWarp = true;
            Dictionary<string, object>[] inputs =
            {
                new Dictionary<string, object>(),
                Args(0.5),
                new Dictionary<string, object> { ["rate"] = "100" },
                Args(100, "warp"),
                Args(1, "warp"),
            };

            foreach (Dictionary<string, object> input in inputs)
                AssertBadRequest(() => service.Set(input));

            AssertNothingTouched();
            Assert.IsTrue(game.AutoWarp);
        }

        // ---- a JSON null (C01 "항목" 표 아래 문장, D01_01)

        [TestMethod]
        public void NullMode_IsTheSameCallAsNoMode()
        {
            foreach (double request in new[] { 60.0, 100.0, 5.0, 1.5, 1e9 })
            {
                foreach (int start in new[] { 0, 2 })
                {
                    Reset();
                    StartRails(start);
                    Dictionary<string, object> omitted = Call(request);
                    game.RunLateUpdate();
                    int omittedIndex = game.Index;
                    string[] omittedOrder = game.Order.ToArray();

                    Reset();
                    StartRails(start);
                    Dictionary<string, object> withNull = service.Set(new Dictionary<string, object> { ["rate"] = request, ["mode"] = null });
                    game.RunLateUpdate();

                    string note = "start " + start + " rate " + request;
                    AssertResponse(withNull, (double)omitted["rate"], (string)omitted["mode"], (double)omitted["requested_rate"], note);
                    Assert.AreEqual(omittedIndex, game.Index, note);
                    CollectionAssert.AreEqual(omittedOrder, game.Order, note);
                }
            }
        }

        // ---- when the limit is asked (D01_03, "허용 상한")

        [TestMethod]
        public void Limit_WithLoweringIsAskedRightAfterTheLowering()
        {
            // The fake's limit depends on the rate in effect: it is lower at rate 1000 than at rate 1.
            StartPhysics(3, 1000);
            game.SoiUt = Ut + 200;

            Dictionary<string, object> response = Call(100);
            game.RunLateUpdate();

            CollectionAssert.AreEqual(
                new[] { "SetRate:0:True", "RailsLimit:4", "CancelAutoWarp", "SetMode:True", "SetRate:4:True" },
                game.Order);
            AssertResponse(response, 100, "rails", 100);
        }

        [TestMethod]
        public void Limit_WithoutLoweringIsAskedBeforeTheFirstWrite()
        {
            StartRails(5);
            game.SoiUt = Ut + 200;

            Dictionary<string, object> response = Call(100);

            Assert.AreEqual("RailsLimit:4", game.Order[0]);
            CollectionAssert.AreEqual(new[] { "RailsLimit:4", "CancelAutoWarp", "SetRate:3:True" }, game.Order);
            AssertResponse(response, 50, "rails", 100);
        }

        [TestMethod]
        public void Limit_OtherModeButNotWarping_IsAskedBeforeTheFirstWrite()
        {
            StartPhysics(0, 1);

            Call(100);

            Assert.AreEqual("RailsLimit:4", game.Order[0]);
        }

        [TestMethod]
        public void Limit_IsNotAskedForPhysicsOrForRateOne()
        {
            StartRails(3);
            Call(3, "physics");
            Call(1);

            Assert.IsFalse(game.Order.Any(o => o.StartsWith("RailsLimit", StringComparison.Ordinal)));
        }

        // ---- the game's own warp-to (D01_03)

        [TestMethod]
        public void AutoWarp_IsCancelledByEveryAcceptedCall()
        {
            (double Rate, string Mode, int Start)[] cases =
            {
                (100, null, 0), (100, null, 4), (4, "physics", 0), (1, null, 0), (1, null, 4), (1.5, null, 4),
            };

            foreach ((double rate, string mode, int start) in cases)
            {
                Reset();
                StartRails(start);
                game.AutoWarp = true;

                Call(rate, mode);
                game.RunLateUpdate();

                Assert.IsFalse(game.AutoWarp, "rate " + rate + " mode " + mode + " start " + start);
            }
        }

        [TestMethod]
        public void AutoWarp_IsCancelledAlsoWhenTheLimitMakesItRateOne()
        {
            game.AutoWarp = true;
            game.RailsAllowed = false;

            AssertResponse(Call(100), 1, "none", 100);

            Assert.IsFalse(game.AutoWarp);
        }

        [TestMethod]
        public void AutoWarp_IsCancelledAfterTheLimitAndBeforeTheModeAndTheRate()
        {
            foreach (int start in new[] { 0, 4 })
            {
                foreach (string mode in new string[] { null, "physics" })
                {
                    Reset();
                    StartRails(start);
                    game.AutoWarp = true;

                    Call(mode == null ? 100 : 4, mode);
                    game.RunLateUpdate();

                    int cancel = game.Order.IndexOf("CancelAutoWarp");
                    int limit = game.Order.FindIndex(o => o.StartsWith("RailsLimit", StringComparison.Ordinal));
                    Assert.IsTrue(cancel >= 0);
                    if (limit >= 0)
                        Assert.IsTrue(limit < cancel, "start " + start + " mode " + mode);
                    for (int i = 0; i < game.Order.Count; i++)
                    {
                        string entry = game.Order[i];
                        if (entry.StartsWith("SetMode", StringComparison.Ordinal) || (entry.StartsWith("SetRate", StringComparison.Ordinal) && entry != "SetRate:0:True"))
                            Assert.IsTrue(cancel < i, "start " + start + " mode " + mode + ": " + entry);
                    }
                }
            }
        }

        [TestMethod]
        public void AutoWarp_RateOneCancelsBeforeTheRate()
        {
            StartRails(4);
            game.AutoWarp = true;

            Call(1);

            CollectionAssert.AreEqual(new[] { "CancelAutoWarp", "SetRate:0:True" }, game.Order);
        }

        /// <summary>The fake game that counts every call the code under test makes, reads included.</summary>
        private sealed class CountingGame : IWarpGame
        {
            private readonly FakeWarpGame inner;

            public CountingGame(FakeWarpGame inner) => this.inner = inner;

            public int Touches { get; set; }

            private T Touch<T>(T value)
            {
                Touches++;
                return value;
            }

            public bool Available => Touch(inner.Available);

            public bool HasVessel => Touch(inner.HasVessel);

            public IReadOnlyList<float> RailsRates => Touch(inner.RailsRates);

            public IReadOnlyList<float> PhysicsRates => Touch(inner.PhysicsRates);

            public bool RailsAllowed => Touch(inner.RailsAllowed);

            public bool PhysicsAllowed => Touch(inner.PhysicsAllowed);

            public double Throttle => Touch(inner.Throttle);

            public double RealTime => Touch(inner.RealTime);

            public bool OverrideOrbit => Touch(inner.OverrideOrbit);

            public WarpReading Read() => Touch(inner.Read());

            public PlanVesselReading ReadPlanVessel(uint vesselId) => Touch(inner.ReadPlanVessel(vesselId));

            public OrbitReading ReadOrbit() => Touch(inner.ReadOrbit());

            public CheckReading ReadCheck(double ut) => Touch(inner.ReadCheck(ut));

            public NodeStartResult ReadNode() => Touch(inner.ReadNode());

            public double? SoiSeconds(double ut) => Touch(inner.SoiSeconds(ut));

            public int RailsLimit(int index, out string reason)
            {
                Touches++;
                return inner.RailsLimit(index, out reason);
            }

            public void AddLateUpdate(Action action)
            {
                Touches++;
                inner.AddLateUpdate(action);
            }

            public void RemoveLateUpdate(Action action)
            {
                Touches++;
                inner.RemoveLateUpdate(action);
            }

            public void SetRate(int index, bool instant)
            {
                Touches++;
                inner.SetRate(index, instant);
            }

            public void SetMode(bool rails)
            {
                Touches++;
                inner.SetMode(rails);
            }

            public void CancelAutoWarp()
            {
                Touches++;
                inner.CancelAutoWarp();
            }

            public void SetThrottle(double value)
            {
                Touches++;
                inner.SetThrottle(value);
            }
        }
    }
}
