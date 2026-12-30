using KspBridge.Mod.Core;
using KspBridge.Mod.Core.Tests;
using KspBridge.Mod.Modules.Control;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Modules.Warp.Tests
{
    /// <summary>Rails warp while a vessel that has had a plan flies beside the active one.</summary>
    [TestClass]
    public sealed class PlanRailsBlockTests
    {
        private const uint Part = 10;

        private FakeWarpGame game;
        private FakePlanWorld world;
        private EventLog events;
        private Coordinator coordinator;
        private PlanRailsBlock block;

        /// <summary>The planned vessel that is not active, as the game shows it: coasting above the atmosphere.</summary>
        private PlanVesselReading other;

        private uint otherId;
        private int planId;

        [TestInitialize]
        public void Init()
        {
            game = new FakeWarpGame();
            world = new FakePlanWorld();
            otherId = world.AddVessel("other", Part).Id;
            events = new EventLog(() => game.Ut);
            StepRegistry registry = new StepRegistry();
            registry.Add(new IdleStepType());
            registry.Add(new WarpStepType(events, game, () => block.Blocking));
            coordinator = new Coordinator(registry, events, () => game.Ut, world, () => null, () => 1);
            block = new PlanRailsBlock(coordinator, game);
            other = new PlanVesselReading { Flying = true };
            game.PlanVessels[otherId] = other;
        }

        private void SubmitOtherPlan()
        {
            planId = (int)coordinator.Submit(
                Json.ParseObject("{\"part_id\":" + Part + ",\"steps\":[{\"type\":\"idle\"}]}"), replace: false)["id"];
            coordinator.FixedUpdate();
        }

        private void EndOtherPlan() => coordinator.AbortPlan(planId, EndReasons.PlannerAbort, null);

        /// <summary>A rails rate from outside the bridge's steps.</summary>
        private void EngageRails()
        {
            game.RailsMode = true;
            game.Index = 4;
            game.Rate = game.TargetRate = game.RailsRates[4];
        }

        private void AssertRailsUntouched(string note)
        {
            Assert.AreEqual(4, game.Index, note);
            Assert.AreEqual(0, game.Calls.Count, note);
        }

        private void AssertRailsDropped(string note)
        {
            Assert.AreEqual(0, game.Index, note);
            Assert.AreEqual(1.0, game.Rate, note);
            Assert.IsTrue(block.Blocking, note);
        }

        [TestMethod]
        public void BurningOrInAtmosphere_RulesOutRails()
        {
            foreach (bool burning in new[] { true, false })
            {
                foreach (bool planEnded in new[] { false, true })
                {
                    Init();
                    string note = (burning ? "burning" : "atmosphere") + (planEnded ? ", plan ended" : ", plan running");
                    other.Thrusting = burning;
                    other.InAtmosphere = !burning;
                    SubmitOtherPlan();
                    if (planEnded)
                        EndOtherPlan();

                    block.Update();
                    Assert.IsTrue(block.Blocking, note);
                }
            }
        }

        [TestMethod]
        public void SetTimeWarpAndWarpStep_DoNotEngageRails()
        {
            FreeWarpService freeWarp = new FreeWarpService(new FreeControlEntry(() => null, () => false), game, _ => { },
                new TranslationStatus(), () => game.Ut, () => block.Blocking);
            Dictionary<string, object> rails100 = new Dictionary<string, object> { ["rate"] = 100.0, ["mode"] = "rails" };
            SubmitOtherPlan();
            EndOtherPlan();
            game.AutoLateUpdate = false;

            freeWarp.Set(rails100);
            Assert.AreEqual(1, game.LateHooked, "no rails rate waits for the LateUpdate");
            other.Thrusting = true;
            block.Update();
            game.RunLateUpdate();
            Assert.AreEqual(0, game.Index, "set_time_warp's waiting rate");

            Dictionary<string, object> response = freeWarp.Set(rails100);
            Assert.AreEqual(1.0, (double)response["rate"]);
            Assert.AreEqual("none", (string)response["mode"]);
            Assert.AreEqual(0, game.LateHooked);
            Assert.AreEqual(0, game.RaiseCalls);

            game.AutoLateUpdate = true;
            int lateAdds = game.LateAdds;
            coordinator.Submit(Json.ParseObject("{\"steps\":[{\"type\":\"warp\",\"params\":{\"seconds\":10}}]}"), replace: false);
            for (int i = 0; i < 2000 && coordinator.Running; i++)
                Frame();

            Assert.IsFalse(coordinator.Running);
            Assert.AreEqual(0, game.RaiseCalls);
            Assert.AreEqual(lateAdds, game.LateAdds, "no rails rate was asked for");
            Dictionary<string, object> completed =
                (Dictionary<string, object>)events.Since(0, 1000).Single(e => (string)e["type"] == "warp_completed")["data"];
            CollectionAssert.Contains((List<object>)completed["blocked"], "other_vessel_flight");

            // A rate the warp step decided before the burn began is not set by the LateUpdate either.
            other.Thrusting = false;
            block.Update();
            game.AutoLateUpdate = false;
            coordinator.Submit(Json.ParseObject("{\"steps\":[{\"type\":\"warp\",\"params\":{\"seconds\":100000}}]}"), replace: false);
            for (int i = 0; i < 200 && game.LateHooked == 0; i++)
                Frame();
            Assert.AreEqual(1, game.LateHooked, "no rails rate waits for the LateUpdate");
            other.Thrusting = true;
            block.Update();
            game.RunLateUpdate();
            Assert.AreEqual(0, game.Index, "the warp step's waiting rate");
            Assert.AreEqual(0, game.RaiseCalls);
        }

        private void Frame() => game.Step(() =>
        {
            coordinator.FixedUpdate();
            block.Update();
        });

        [TestMethod]
        public void EnteringTheAtmosphereDuringRails_Drops()
        {
            SubmitOtherPlan();
            EngageRails();
            block.Update();
            Assert.IsFalse(block.Blocking);
            AssertRailsUntouched("above the atmosphere");

            other.InAtmosphere = true;
            block.Update();

            AssertRailsDropped("in the atmosphere");
        }

        [TestMethod]
        public void NoReason_LeavesRailsAllowed()
        {
            EngageRails();
            block.Update();
            Assert.IsFalse(block.Blocking, "no planned vessel");
            AssertRailsUntouched("no planned vessel");

            Dictionary<string, PlanVesselReading> quiet = new Dictionary<string, PlanVesselReading>
            {
                ["coasting above the atmosphere"] = new PlanVesselReading { Flying = true },
                ["landed"] = new PlanVesselReading { Thrusting = true, InAtmosphere = true },
                ["out of physics range"] =
                    new PlanVesselReading { Flying = true, OutOfRange = true, Thrusting = true, InAtmosphere = true },
                ["active"] = new PlanVesselReading { Flying = true, Active = true, Thrusting = true, InAtmosphere = true },
            };
            foreach (KeyValuePair<string, PlanVesselReading> pair in quiet)
            {
                Init();
                game.PlanVessels[otherId] = pair.Value;
                SubmitOtherPlan();
                block.Update();
                Assert.IsFalse(block.Blocking, pair.Key);

                EngageRails();
                block.Update();
                Assert.IsFalse(block.Blocking, pair.Key);
                AssertRailsUntouched(pair.Key);
            }

            Init();
            other.Thrusting = true;
            SubmitOtherPlan();
            block.Update();
            Assert.IsTrue(block.Blocking);
            other.Thrusting = false;
            block.Update();
            Assert.IsFalse(block.Blocking, "the burn ended");
            EngageRails();
            block.Update();
            AssertRailsUntouched("the burn ended");

            Init();
            other.Thrusting = true;
            SubmitOtherPlan();
            block.Update();
            game.PlanVessels.Remove(otherId);
            block.Update();
            Assert.IsFalse(block.Blocking, "the vessel is gone");
            EngageRails();
            block.Update();
            AssertRailsUntouched("the vessel is gone");
        }

        private sealed class IdleStepType : IStepType
        {
            public string Name => "idle";

            public string Describe() => "test step";

            public IStepRun Create(Dictionary<string, object> parameters) => new Run();

            private sealed class Run : IStepRun
            {
                public void Begin(StepContext context)
                {
                }

                public StepResult Judge(StepContext context) => StepResult.Running;

                public void Control(FlightCtrlState state, StepContext context)
                {
                }

                public void End(string reason)
                {
                }
            }
        }
    }
}
