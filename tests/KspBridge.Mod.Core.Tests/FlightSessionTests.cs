using Microsoft.VisualStudio.TestTools.UnitTesting;
using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Core.Tests
{
    /// <summary>
    /// A test that raises the space center's GUI ready signal does so in frame 2 or frame 5, so with the default delay of
    /// 14 frames the markers are placed in frame 16 or frame 19.
    /// The stockSceneReady field stands for stock's MessageSystem.Ready: requesting a scene clears it and raising the GUI
    /// ready signal sets it, and a test of a generation that starts before the signal without a request clears it itself.
    /// </summary>
    [TestClass]
    public sealed class FlightSessionTests
    {
        private const string SpaceCenterLoadingReason = "scene SPACECENTER is loading; call wait_ready";

        private readonly Subscriptions subscriptions = new Subscriptions(null);
        private readonly FakePlanWorld world = new FakePlanWorld();
        private readonly List<Vessel> resumed = new List<Vessel>();
        private GameScenes sceneBeforeTest;
        private int frame;
        private bool stockSceneReady = true;

        [TestInitialize]
        public void EnterSpaceCenter()
        {
            sceneBeforeTest = HighLogic.LoadedScene;
            HighLogic.LoadedScene = GameScenes.SPACECENTER;
        }

        [TestCleanup]
        public void LeaveSpaceCenter()
        {
            subscriptions.ReleaseAll();
            HighLogic.LoadedScene = sceneBeforeTest;
        }

        [TestMethod]
        public void BlockReason_WhileLoading_PointsToWaitReady()
        {
            FlightSession session = new FlightSession();
            session.Restore(new Dictionary<string, object> { ["loading"] = true, ["requested_scene"] = "FLIGHT" });

            Assert.AreEqual("scene FLIGHT is loading; call wait_ready", session.BlockReason());
        }

        [TestMethod]
        public void BlockReason_SpaceCenterGuiReady_BlocksThroughMarkerPlacementFrame()
        {
            FlightSession session = StartGeneration(null);
            RequestScene(0, GameScenes.SPACECENTER);
            AssertBlocked(session, 0, 1);
            RaiseGuiReady(2, GameScenes.SPACECENTER);

            AssertBlocked(session, 2, 16);
            AssertReady(session, 17, 18);
            AssertReady(session, 100, 100);
        }

        [TestMethod]
        public void BlockReason_MarkerPlacementWindow_GivesSameReasonAsLoading()
        {
            FlightSession session = StartGeneration(null);
            RequestScene(0, GameScenes.SPACECENTER);
            frame = 1;
            Assert.AreEqual(SpaceCenterLoadingReason, session.BlockReason());
            RaiseGuiReady(2, GameScenes.SPACECENTER);

            for (frame = 2; frame <= 16; frame++)
                Assert.AreEqual(SpaceCenterLoadingReason, session.BlockReason(), "frame " + frame);
        }

        [TestMethod]
        public void BlockReason_EditorScene_IsReadyAtGuiReadySignal()
        {
            FlightSession session = StartGeneration(null);
            RequestScene(0, GameScenes.EDITOR);
            AssertBlocked(session, 1, 1);
            RaiseGuiReady(2, GameScenes.EDITOR);

            AssertReady(session, 2, 2);
        }

        [TestMethod]
        public void BlockReason_OtherSceneRequestedInsideWindow_IsReadyAtThatScenesGuiReadySignal()
        {
            FlightSession session = StartGeneration(null);
            RequestScene(0, GameScenes.SPACECENTER);
            RaiseGuiReady(2, GameScenes.SPACECENTER);
            RequestScene(5, GameScenes.EDITOR);
            AssertBlocked(session, 5, 6);
            RaiseGuiReady(7, GameScenes.EDITOR);

            AssertReady(session, 7, 7);
        }

        [TestMethod]
        public void Restore_SnapshotInsideWindow_KeepsBlockingThroughMarkerPlacementFrame()
        {
            FlightSession first = StartGeneration(null);
            RequestScene(0, GameScenes.SPACECENTER);
            RaiseGuiReady(2, GameScenes.SPACECENTER);
            frame = 10;

            FlightSession second = Reload(first);

            AssertBlocked(second, 10, 16);
            AssertReady(second, 17, 17);
        }

        [TestMethod]
        public void Restore_SnapshotAfterWindow_IsReady()
        {
            FlightSession first = StartGeneration(null);
            RequestScene(0, GameScenes.SPACECENTER);
            RaiseGuiReady(2, GameScenes.SPACECENTER);
            frame = 20;

            FlightSession second = Reload(first);

            AssertReady(second, 20, 20);
        }

        [TestMethod]
        public void Restore_SnapshotWhileLoading_StartsWindowAtGuiReadySignal()
        {
            FlightSession first = StartGeneration(null);
            RequestScene(0, GameScenes.SPACECENTER);
            frame = 1;

            FlightSession second = Reload(first);
            RaiseGuiReady(5, GameScenes.SPACECENTER);

            AssertBlocked(second, 5, 19);
            AssertReady(second, 20, 20);
        }

        [TestMethod]
        public void Restore_SnapshotRestoredTwiceInsideWindow_KeepsBlockingThroughMarkerPlacementFrame()
        {
            FlightSession first = StartGeneration(null);
            RequestScene(0, GameScenes.SPACECENTER);
            RaiseGuiReady(2, GameScenes.SPACECENTER);
            frame = 10;
            FlightSession second = Reload(first);
            frame = 12;

            FlightSession third = Reload(second);

            AssertBlocked(third, 12, 16);
            AssertReady(third, 17, 17);
        }

        [TestMethod]
        public void Restore_SnapshotFromGenerationWithoutGuiReadyFrameWhileLoading_StartsWindowAtGuiReadySignal()
        {
            stockSceneReady = false;
            frame = 1;
            FlightSession session = StartGeneration(SnapshotWithoutGuiReadyFrame(loading: true));
            AssertBlocked(session, 1, 4);
            RaiseGuiReady(5, GameScenes.SPACECENTER);

            AssertBlocked(session, 5, 19);
            AssertReady(session, 20, 20);
        }

        [TestMethod]
        public void Restore_SnapshotFromGenerationWithoutGuiReadyFrameInsideWindow_DoesNotBlock()
        {
            frame = 10;

            FlightSession session = StartGeneration(SnapshotWithoutGuiReadyFrame(loading: false));

            AssertReady(session, 10, 30);
        }

        [TestMethod]
        public void Restore_SnapshotFromGenerationWithoutGuiReadyFrameAfterWindow_DoesNotBlock()
        {
            frame = 20;

            FlightSession session = StartGeneration(SnapshotWithoutGuiReadyFrame(loading: false));

            AssertReady(session, 20, 30);
        }

        [TestMethod]
        public void Restore_SnapshotWithNullGuiReadyFrame_DoesNotBlock()
        {
            Dictionary<string, object> snapshot = SnapshotWithoutGuiReadyFrame(loading: false);
            snapshot["gui_ready_frame"] = null;
            frame = 10;

            FlightSession session = StartGeneration(snapshot);

            AssertReady(session, 10, 30);
        }

        [TestMethod]
        public void Restore_NullSnapshot_DoesNotBlock()
        {
            frame = 10;

            FlightSession session = StartGeneration(null);

            AssertReady(session, 10, 30);
        }

        [TestMethod]
        public void Hook_SpaceCenterStillLoadingAndNothingHandedOver_BlocksThroughMarkerPlacementFrame()
        {
            FlightSession session = StartGenerationBeforeSignal(null);

            AssertBlocksThroughMarkerPlacementFrame(session);
        }

        [TestMethod]
        public void Hook_SpaceCenterStillLoadingAndStateFromAnotherScene_BlocksThroughMarkerPlacementFrame()
        {
            FlightSession session = StartGenerationBeforeSignal(StaleSnapshot("EDITOR", null));

            AssertBlocksThroughMarkerPlacementFrame(session);
        }

        [TestMethod]
        public void Hook_SpaceCenterStillLoadingAndStateFromAnEarlierSpaceCenterLoad_BlocksThroughMarkerPlacementFrame()
        {
            FlightSession session = StartGenerationBeforeSignal(StaleSnapshot("SPACECENTER", -100.0));

            AssertBlocksThroughMarkerPlacementFrame(session);
        }

        [TestMethod]
        public void Hook_RecoveredGenerationReloadedInsideWindow_KeepsBlockingThroughMarkerPlacementFrame()
        {
            FlightSession first = StartGenerationBeforeSignal(StaleSnapshot("EDITOR", null));
            RaiseGuiReady(5, GameScenes.SPACECENTER);
            frame = 10;

            FlightSession second = Reload(first);

            AssertBlocked(second, 10, 19);
            AssertReady(second, 20, 20);
        }

        [TestMethod]
        public void Hook_StockStillLoadingAnotherScene_DoesNotBlock()
        {
            HighLogic.LoadedScene = GameScenes.EDITOR;
            stockSceneReady = false;
            frame = 10;

            FlightSession session = StartGeneration(null);

            AssertReady(session, 10, 30);
        }

        [TestMethod]
        [DataRow("SPACECENTER")]
        [DataRow("EDITOR")]
        public void Hook_SpaceCenterReadyAndLoadingHandedOver_DoesNotBlock(string requestedScene)
        {
            Dictionary<string, object> snapshot = StaleSnapshot(requestedScene, null);
            snapshot["loading"] = true;
            frame = 10;

            FlightSession session = StartGeneration(snapshot);

            AssertReady(session, 10, 30);
        }

        [TestMethod]
        public void VesselChange_ResumesTheNewVesselsControlState()
        {
            StartSession(out _, out _);
            HighLogic.LoadedScene = GameScenes.FLIGHT;
            Vessel vessel = new Vessel();

            GameEvents.onVesselChange.Fire(vessel);

            Assert.AreSame(vessel, resumed.Single());

            resumed.Clear();
            GameEvents.onGameSceneLoadRequested.Fire(GameScenes.FLIGHT);
            GameEvents.onVesselChange.Fire(vessel);

            Assert.AreEqual(0, resumed.Count, "while a scene is loading");
        }

        [TestMethod]
        public void VesselChange_KeepsRunningAndWaitingPlans()
        {
            FlightSession session = StartSessionWithPlans(out Coordinator coordinator, out EventLog events, withRunningPlans: true);
            int sessionId = session.Id;
            HighLogic.LoadedScene = GameScenes.FLIGHT;
            coordinator.FixedUpdate();
            CollectionAssert.AreEqual(new[] { "1 running", "2 running", "3 waiting" }, States(coordinator));

            world.Active = world.AddVessel("new active");
            GameEvents.onVesselChange.Fire(GameVessel(world.Active));
            coordinator.FixedUpdate();

            CollectionAssert.AreEqual(new[] { "1 running", "2 running", "3 waiting" }, States(coordinator));
            Assert.AreEqual(0, events.Since(0, 1000).Count(e => (string)e["type"] == "plan_aborted"));
            Assert.AreEqual(sessionId, session.Id);
        }

        [TestMethod]
        public void VesselChange_AfterADocking_KeepsTheOtherPlans()
        {
            StartSessionWithPlans(out Coordinator coordinator, out EventLog events, withRunningPlans: true);
            world.AddVessel("third", 20);
            coordinator.Submit(ProbeStepType.Plan(20, null, ProbeStepType.Step("d")), replace: false);
            HighLogic.LoadedScene = GameScenes.FLIGHT;
            coordinator.FixedUpdate();
            IPlanVessel merged = world.FindByPart(10);

            coordinator.End(1, EndReasons.Docked, "docked");
            coordinator.End(2, EndReasons.Docked, "docked");
            world.Active = (FakePlanVessel)merged;
            GameEvents.onVesselChange.Fire(GameVessel(merged));
            coordinator.FixedUpdate();

            CollectionAssert.AreEqual(new[] { "3 waiting", "4 running" }, States(coordinator));
            CollectionAssert.AreEqual(new[] { "1 docked", "2 docked" },
                events.Since(0, 1000).Where(e => (string)e["type"] == "plan_aborted")
                    .Select(e => e["plan_id"] + " " + ((Dictionary<string, object>)e["data"])["end_reason"]).ToArray());
        }

        [TestMethod]
        public void VesselChange_StatusKeepsTheFlightsPlans()
        {
            FlightSession session = StartSession(out Coordinator coordinator, out _);
            FakePlanVessel other = world.AddVessel("other", 10);
            HighLogic.LoadedScene = GameScenes.FLIGHT;
            Assert.IsNull(coordinator.StatusSummary(session.Id));
            int first = (int)coordinator.Submit(ProbeStepType.Plan(null, null, ProbeStepType.Step("a")), replace: false)["id"];
            coordinator.AbortPlan(first, EndReasons.PlannerAbort, null);

            world.Active = other;
            GameEvents.onVesselChange.Fire(GameVessel(other));

            Assert.AreEqual(first, coordinator.StatusSummary(session.Id)["id"]);

            int second = (int)coordinator.Submit(ProbeStepType.Plan(null, null, ProbeStepType.Step("b")), replace: false)["id"];
            coordinator.FixedUpdate();

            Assert.AreEqual(second, coordinator.StatusSummary(session.Id)["id"]);
            Assert.AreEqual("running", coordinator.StatusSummary(session.Id)["state"]);

            GameEvents.onGameSceneLoadRequested.Fire(GameScenes.FLIGHT);

            Assert.IsNull(coordinator.StatusSummary(session.Id));
        }

        [TestMethod]
        [DataRow(GameScenes.SPACECENTER, GameScenes.EDITOR, EndReasons.SceneChange, true)]
        [DataRow(GameScenes.SPACECENTER, GameScenes.EDITOR, EndReasons.SceneChange, false)]
        [DataRow(GameScenes.FLIGHT, GameScenes.FLIGHT, EndReasons.NewFlight, true)]
        [DataRow(GameScenes.FLIGHT, GameScenes.FLIGHT, EndReasons.NewFlight, false)]
        public void SceneLoad_EndsRunningAndWaitingPlans(GameScenes loaded, GameScenes requested, string reason,
            bool withRunningPlans)
        {
            FlightSession session = StartSessionWithPlans(out Coordinator coordinator, out EventLog events, withRunningPlans);
            int open = coordinator.PlanListWithProgress().Count;
            HighLogic.LoadedScene = loaded;

            GameEvents.onGameSceneLoadRequested.Fire(requested);

            AssertAllEnded(coordinator, events, open, reason);
        }

        /// <summary>
        /// A hooked session whose coordinator holds a waiting plan, and with <paramref name="withRunningPlans"/> a running plan
        /// with part_id and one without.
        /// </summary>
        private FlightSession StartSessionWithPlans(out Coordinator coordinator, out EventLog events, bool withRunningPlans)
        {
            FlightSession session = StartSession(out coordinator, out events);
            world.MoveParts(world.Active, 1, 2);
            world.AddVessel("other", 10);
            if (withRunningPlans)
            {
                coordinator.Submit(ProbeStepType.Plan(null, null, ProbeStepType.Step("a")), replace: false);
                coordinator.Submit(ProbeStepType.Plan(10, null, ProbeStepType.Step("b")), replace: false);
            }
            coordinator.Submit(ProbeStepType.Plan(1, 2, ProbeStepType.Step("c")), replace: false);
            return session;
        }

        /// <summary>A hooked session and its coordinator with no plans; its calls into the game are fakes.</summary>
        private FlightSession StartSession(out Coordinator coordinator, out EventLog events)
        {
            FlightSession session = new FlightSession(() => frame, readStockSceneReady: () => stockSceneReady,
                resumeControlState: resumed.Add);
            StepRegistry registry = new StepRegistry();
            registry.Add(new ProbeStepType());
            events = new EventLog(() => 0);
            coordinator = new Coordinator(registry, events, () => 0, world, () => null, () => session.Id);
            session.Hook(subscriptions, coordinator);
            return session;
        }

        private static Vessel GameVessel(IPlanVessel vessel) => new Vessel { persistentId = vessel.Id };

        /// <summary>"id state" of every running or waiting plan.</summary>
        private static string[] States(Coordinator coordinator)
            => coordinator.PlanListWithProgress().Cast<Dictionary<string, object>>()
                .Select(p => p["id"] + " " + p["state"]).ToArray();

        private static void AssertAllEnded(Coordinator coordinator, EventLog events, int plans, string reason)
        {
            Assert.AreEqual(0, coordinator.PlanListWithProgress().Count);
            List<Dictionary<string, object>> ends = events.Since(0, 1000).FindAll(e => (string)e["type"] == "plan_aborted");
            Assert.AreEqual(plans, ends.Count);
            foreach (Dictionary<string, object> end in ends)
                Assert.AreEqual(reason, ((Dictionary<string, object>)end["data"])["end_reason"]);
        }

        /// <summary>State that does not describe the space center load in progress.</summary>
        private static Dictionary<string, object> StaleSnapshot(string requestedScene, double? guiReadyFrame) => new Dictionary<string, object>
        {
            ["id"] = 5.0,
            ["loading"] = false,
            ["requested_scene"] = requestedScene,
            ["gui_ready_frame"] = guiReadyFrame,
        };

        /// <summary>The keys handed over by a generation that does not record the GUI ready frame.</summary>
        private static Dictionary<string, object> SnapshotWithoutGuiReadyFrame(bool loading) => new Dictionary<string, object>
        {
            ["id"] = 5.0,
            ["loading"] = loading,
            ["requested_scene"] = "SPACECENTER",
        };

        /// <summary>Restores, then hooks, in the order of LogicEntry.Start.</summary>
        private FlightSession StartGeneration(Dictionary<string, object> snapshot)
        {
            FlightSession session = new FlightSession(() => frame, readStockSceneReady: () => stockSceneReady);
            session.Restore(snapshot);
            session.Hook(subscriptions, null);
            return session;
        }

        /// <summary>Starts a generation in frame 1, while the space center load is still waiting for the GUI ready signal.</summary>
        private FlightSession StartGenerationBeforeSignal(Dictionary<string, object> snapshot)
        {
            stockSceneReady = false;
            frame = 1;
            return StartGeneration(snapshot);
        }

        /// <summary>Releases the old generation's hooks and hands its state over as JSON, like a logic reload.</summary>
        private FlightSession Reload(FlightSession previous)
        {
            string carry = Json.Write(previous.Snapshot());
            subscriptions.ReleaseAll();
            return StartGeneration(Json.ParseObject(carry));
        }

        private void RequestScene(int atFrame, GameScenes scene)
        {
            frame = atFrame;
            stockSceneReady = false;
            GameEvents.onGameSceneLoadRequested.Fire(scene);
        }

        private void RaiseGuiReady(int atFrame, GameScenes scene)
        {
            frame = atFrame;
            stockSceneReady = true;
            GameEvents.onLevelWasLoadedGUIReady.Fire(scene);
        }

        /// <summary>Raises the GUI ready signal in frame 5 for a generation that started in frame 1.</summary>
        private void AssertBlocksThroughMarkerPlacementFrame(FlightSession session)
        {
            for (frame = 1; frame <= 4; frame++)
                Assert.AreEqual(SpaceCenterLoadingReason, session.BlockReason(), "frame " + frame);
            RaiseGuiReady(5, GameScenes.SPACECENTER);
            AssertBlocked(session, 5, 19);
            AssertReady(session, 20, 20);
        }

        private void AssertBlocked(FlightSession session, int firstFrame, int lastFrame)
        {
            for (frame = firstFrame; frame <= lastFrame; frame++)
                Assert.IsNotNull(session.BlockReason(), "frame " + frame);
        }

        private void AssertReady(FlightSession session, int firstFrame, int lastFrame)
        {
            for (frame = firstFrame; frame <= lastFrame; frame++)
                Assert.IsNull(session.BlockReason(), "frame " + frame);
        }
    }
}
