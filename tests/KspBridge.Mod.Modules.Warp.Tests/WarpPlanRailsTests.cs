using KspBridge.Mod.Core;
using KspBridge.Mod.Core.Tests;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System;
using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Modules.Warp.Tests
{
    /// <summary>The step warp beside plans of other vessels.</summary>
    [TestClass]
    public sealed class WarpPlanRailsTests
    {
        private const string Endless = "{\"type\":\"endless\"}";

        private FakeWarpGame game;
        private FakePlanWorld world;
        private EventLog events;
        private Coordinator coordinator;

        [TestInitialize]
        public void Init()
        {
            game = new FakeWarpGame();
            world = new FakePlanWorld();
            world.AddVessel("other", 10);
            events = new EventLog(() => game.Ut);
            StepRegistry registry = new StepRegistry();
            registry.Add(new EndlessStepType());
            registry.Add(new WarpStepType(events, game));
            coordinator = new Coordinator(registry, events, () => game.Ut, world, () => null, () => 1);
        }

        private int Submit(string step, uint? partId = null, uint? separatedFrom = null, bool replace = false)
            => (int)coordinator.Submit(Plan(step, partId, separatedFrom), replace)["id"];

        private static Dictionary<string, object> Plan(string step, uint? partId, uint? separatedFrom)
            => Json.ParseObject("{\"steps\":[" + step + "]"
                + (partId.HasValue ? ",\"part_id\":" + partId : "")
                + (separatedFrom.HasValue ? ",\"start\":{\"separated_from\":" + separatedFrom + "}" : "")
                + "}");

        private static string Warp(double seconds) => "{\"type\":\"warp\",\"params\":{\"seconds\":" + seconds + "}}";

        private void Frame() => game.Step(coordinator.FixedUpdate);

        private bool OnRailsWarp => game.OnRails && game.RailsMode && game.Index > 0;

        private void RunToRails()
        {
            for (int i = 0; i < 200 && !OnRailsWarp; i++)
                Frame();
            Assert.IsTrue(OnRailsWarp, "no rails warp");
        }

        private Dictionary<string, object> Data(string type)
            => (Dictionary<string, object>)events.Since(0, 1000).Single(e => (string)e["type"] == type)["data"];

        private string[] Open()
            => coordinator.PlanListWithProgress().Cast<Dictionary<string, object>>().Select(p => p["id"] + " " + p["state"]).ToArray();

        [TestMethod]
        public void Warp_WithAnotherVesselsPlan_StaysOffRails_ThenUsesRails()
        {
            int other = Submit(Endless, partId: 10);
            Submit(Warp(1000));

            for (int i = 0; i < 200; i++)
            {
                Frame();
                Assert.IsFalse(game.OnRails);
                Assert.AreEqual(1.0, game.Rate);
            }
            Assert.AreEqual(0, game.RaiseCalls);
            Assert.AreEqual(0, game.LateAdds, "no rails rate was asked for");

            coordinator.AbortPlan(other, EndReasons.PlannerAbort, null);
            RunToRails();
            for (int i = 0; i < 200000 && coordinator.Running; i++)
                Frame();

            Assert.IsFalse(coordinator.Running);
            Dictionary<string, object> completed = Data("warp_completed");
            CollectionAssert.Contains((List<object>)completed["blocked"], "other_vessel_plan");
            Assert.IsTrue((double)completed["max_rails_rate"] > 1);
        }

        [TestMethod]
        public void BlockedNow_NamesAnotherPlan_AlsoWhenRailsAlreadyRun()
        {
            bool blocked = false;
            WarpSession session = StartSession(() => blocked);
            for (int i = 0; i < 200 && !OnRailsWarp; i++)
                game.Step(() => session.Tick(game.Ut));
            Assert.IsTrue(OnRailsWarp, "no rails warp");

            blocked = true;
            game.Step(() =>
            {
                session.Tick(game.Ut);
                Assert.AreEqual(0, game.Index, "in the same physics frame");
                Assert.AreEqual("other_vessel_plan", session.BlockedNow);
            });

            game = new FakeWarpGame { AutoLateUpdate = false };
            blocked = false;
            session = StartSession(() => blocked);
            for (int i = 0; i < 200 && game.LateHooked == 0; i++)
                game.Step(() => session.Tick(game.Ut));
            Assert.AreEqual(1, game.LateHooked, "no rails rate waits for the LateUpdate");

            blocked = true;
            game.RunLateUpdate();

            Assert.AreEqual(0, game.Index);
            Assert.AreEqual(1.0, game.Rate);
            Assert.AreEqual(0, game.RaiseCalls);
            Assert.AreEqual(0, game.LateHooked);
        }

        private WarpSession StartSession(Func<bool> blockedByPlan)
        {
            WarpSession session = new WarpSession(game, new WarpArgs { Goal = WarpGoal.Seconds, Value = 100000 }, blockedByPlan);
            game.Step(() =>
            {
                session.Start(game.Ut);
                session.Tick(game.Ut);
            });
            return session;
        }

        [TestMethod]
        public void OnRails_ImmediatePlanOfAnotherVessel_IsBadRequest_WaitingPlanDoesNotBlock()
        {
            world.MoveParts(world.Active, 1, 2);
            Submit(Endless, partId: 1, separatedFrom: 2);
            Submit(Warp(100000));
            RunToRails();
            string[] open = Open();
            long lastSeq = events.LastSeq;
            int nextId = coordinator.NextPlanId;

            foreach (bool replace in new[] { false, true })
            {
                BridgeException refused = Assert.ThrowsExactly<BridgeException>(
                    () => Submit(Endless, partId: 10, replace: replace));
                Assert.AreEqual("bad_request", refused.Code);
            }
            CollectionAssert.AreEqual(open, Open());
            Assert.AreEqual(lastSeq, events.LastSeq);
            Assert.AreEqual(nextId, coordinator.NextPlanId);

            Assert.AreEqual(nextId, Submit(Endless, replace: true));
        }

        private sealed class EndlessStepType : IStepType
        {
            public string Name => "endless";

            public string Describe() => "test step";

            public IStepRun Create(Dictionary<string, object> parameters) => new EndlessRun();
        }

        private sealed class EndlessRun : IStepRun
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
