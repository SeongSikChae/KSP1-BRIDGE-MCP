using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Core
{
    /// <summary>
    /// Tracks scene loads and flight identity. A scene load ends every running or waiting plan with a reason, forgets the
    /// vessels that have had a plan, and starts a new session id, so status never shows a previous flight's plan.
    /// An active-vessel change in flight keeps the plans and the session id. The new active vessel gets its own control state
    /// back, so the global input does not write the previous vessel's throttle to it.
    /// HighLogic.LoadScene sets LoadedScene at request time, so a load counts as finished only on the requested scene's
    /// ready signal (FLIGHT: onFlightReady; others: onLevelWasLoadedGUIReady).
    /// The space center stays not ready for a while after that signal: stock places the landed-vessel markers 14 frames
    /// later, and a scene load requested in that frame leaves an empty marker behind.
    /// A generation that starts in the space center takes from stock's MessageSystem.Ready whether the scene is still
    /// loading, because it may have seen neither the load request nor the GUI ready signal.
    /// </summary>
    public sealed class FlightSession
    {
        // Stock KSCVesselMarkers places the markers on the 15th deferred call after its Awake.
        private const int StockMarkerPlacementDelayFrames = 14;

        private readonly Func<int> currentFrame;
        private readonly int markerPlacementDelayFrames;
        private readonly Func<bool> readStockSceneReady;
        private readonly Action<Vessel> resumeControlState;
        private int? spaceCenterGuiReadyFrame;
        private ICoordinator coordinator;
        private PlannedVessels planned;

        public FlightSession(Func<int> currentFrame = null, int markerPlacementDelayFrames = StockMarkerPlacementDelayFrames,
            Func<bool> readStockSceneReady = null, Action<Vessel> resumeControlState = null)
        {
            this.currentFrame = currentFrame ?? UnityFrameCount;
            this.markerPlacementDelayFrames = markerPlacementDelayFrames;
            this.readStockSceneReady = readStockSceneReady ?? StockSceneReady;
            this.resumeControlState = resumeControlState ?? ResumeStockControlState;
        }

        public int Id { get; private set; } = 1;
        public bool Loading { get; private set; }
        public GameScenes? RequestedScene { get; private set; }

        public string Scene => HighLogic.LoadedScene.ToString();

        public bool InFlight => HighLogic.LoadedScene == GameScenes.FLIGHT;

        /// <summary>Requests may touch the game: no scene load in progress and the scene is usable.</summary>
        public bool Ready => BlockReason() == null;

        public string BlockReason()
        {
            if (Loading)
                return SceneLoadingReason();
            if (RequestedScene == GameScenes.SPACECENTER && spaceCenterGuiReadyFrame is int guiReadyFrame
                && currentFrame() <= guiReadyFrame + markerPlacementDelayFrames)
                return SceneLoadingReason();
            if (HighLogic.LoadedScene == GameScenes.LOADING || HighLogic.LoadedScene == GameScenes.LOADINGBUFFER)
                return "game is loading";
            if (InFlight && (!FlightGlobals.ready || FlightGlobals.ActiveVessel == null))
                return "flight scene is not ready";
            return null;
        }

        /// <summary>Why a plan cannot start now, or null.</summary>
        public string PlanBlockReason()
        {
            string reason = BlockReason();
            if (reason != null)
                return reason;
            if (!InFlight)
                return "plans run in the flight scene (now " + Scene + ")";
            // The game keeps a destroyed vessel active until the player leaves or another vessel takes over.
            return FlightGlobals.ActiveVessel.state == Vessel.State.DEAD
                ? "the active vessel is destroyed; revert the flight or switch to another vessel"
                : null;
        }

        public void Hook(Subscriptions subscriptions, ICoordinator coordinator, PlannedVessels planned = null)
        {
            this.coordinator = coordinator;
            this.planned = planned;
            subscriptions.Add(GameEvents.onGameSceneLoadRequested, OnLoadRequested);
            subscriptions.Add(GameEvents.onFlightReady, OnFlightReady);
            subscriptions.Add(GameEvents.onLevelWasLoadedGUIReady, OnLevelReady);
            subscriptions.Add(GameEvents.onVesselChange, OnVesselChange);
            if (HighLogic.LoadedScene == GameScenes.SPACECENTER)
                TakeSpaceCenterLoadStateFromStock();
        }

        private static int UnityFrameCount() => UnityEngine.Time.frameCount;

        private static bool StockSceneReady() => KSP.UI.Screens.MessageSystem.Ready;

        private static void ResumeStockControlState(Vessel vessel) => FlightInputHandler.ResumeVesselCtrlState(vessel);

        private void TakeSpaceCenterLoadStateFromStock()
        {
            Loading = !readStockSceneReady();
            if (Loading)
            {
                RequestedScene = GameScenes.SPACECENTER;
                spaceCenterGuiReadyFrame = null;
            }
        }

        private string SceneLoadingReason() => "scene " + RequestedScene + " is loading; call wait_ready";

        private void OnLoadRequested(GameScenes scene)
        {
            string reason = InFlight && scene == GameScenes.FLIGHT ? EndReasons.NewFlight : EndReasons.SceneChange;
            coordinator?.Abort(reason, "scene load requested: " + scene);
            // After the plans have ended, which records their vessels. The ranges are not written back: the game could put a far
            // vessel on rails or destroy it before the scene changes, and the next scene's vessels get the default ranges anyway.
            planned?.Clear();
            Loading = true;
            RequestedScene = scene;
            spaceCenterGuiReadyFrame = null;
            Id++;
        }

        private void OnFlightReady()
        {
            if (RequestedScene == GameScenes.FLIGHT)
                Loading = false;
        }

        private void OnLevelReady(GameScenes scene)
        {
            if (scene != RequestedScene || scene == GameScenes.FLIGHT)
                return;
            Loading = false;
            if (scene == GameScenes.SPACECENTER)
                spaceCenterGuiReadyFrame = currentFrame();
        }

        private void OnVesselChange(Vessel vessel)
        {
            if (!InFlight || Loading)
                return;
            resumeControlState(vessel);
        }

        public Dictionary<string, object> Snapshot() => new Dictionary<string, object>
        {
            ["id"] = Id,
            ["loading"] = Loading,
            ["requested_scene"] = RequestedScene?.ToString(),
            ["gui_ready_frame"] = spaceCenterGuiReadyFrame,
        };

        public void Restore(Dictionary<string, object> snapshot)
        {
            if (snapshot == null)
                return;
            if (snapshot.TryGetValue("id", out object id) && id is double d)
                Id = (int)d;
            if (snapshot.TryGetValue("loading", out object loading) && loading is bool b)
                Loading = b;
            if (snapshot.TryGetValue("requested_scene", out object scene) && scene is string s
                && Enum.TryParse(s, out GameScenes parsed))
                RequestedScene = parsed;
            if (snapshot.TryGetValue("gui_ready_frame", out object frame) && frame is double f)
                spaceCenterGuiReadyFrame = (int)f;
        }
    }
}
