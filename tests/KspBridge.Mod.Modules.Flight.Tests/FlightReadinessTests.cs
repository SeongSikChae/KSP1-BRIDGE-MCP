using Microsoft.VisualStudio.TestTools.UnitTesting;

namespace KspBridge.Mod.Modules.Flight.Tests
{
    [TestClass]
    public sealed class FlightReadinessTests
    {
        private static FlightReadinessInput Ready() => new FlightReadinessInput
        {
            GameLoaded = true,
            SceneName = "FLIGHT",
            InFlight = true,
            HasActiveVessel = true,
        };

        [TestMethod]
        public void Ready_IsNull()
        {
            Assert.IsNull(FlightReadiness.Judge(Ready(), "get_flight"));
        }

        [TestMethod]
        public void NoGame_IsNotReady()
        {
            FlightReadinessInput input = Ready();
            input.GameLoaded = false;
            input.SceneName = "MAINMENU";
            StringAssert.Contains(FlightReadiness.Judge(input, "get_flight"), "no game");
        }

        [TestMethod]
        public void SceneLoading_UsesTheCoreReason()
        {
            FlightReadinessInput input = Ready();
            input.CoreBlockReason = "scene FLIGHT is loading; poll get_status until ready=true";
            Assert.AreEqual(input.CoreBlockReason, FlightReadiness.Judge(input, "get_flight"));
        }

        [TestMethod]
        public void NotFlight_NamesTheScene()
        {
            FlightReadinessInput input = Ready();
            input.InFlight = false;
            input.SceneName = "SPACECENTER";
            string reason = FlightReadiness.Judge(input, "get_flight");
            StringAssert.Contains(reason, "flight scene");
            StringAssert.Contains(reason, "SPACECENTER");
        }

        [TestMethod]
        public void NotFlight_NamesTheCalledTool()
        {
            FlightReadinessInput input = Ready();
            input.InFlight = false;
            input.SceneName = "SPACECENTER";
            Assert.AreEqual("get_parts needs the flight scene (now SPACECENTER)", FlightReadiness.Judge(input, "get_parts"));
        }

        [TestMethod]
        public void NotFlight_KeepsTheGetFlightMessage()
        {
            FlightReadinessInput input = Ready();
            input.InFlight = false;
            input.SceneName = "SPACECENTER";
            Assert.AreEqual("get_flight needs the flight scene (now SPACECENTER)", FlightReadiness.Judge(input, "get_flight"));
        }

        [TestMethod]
        public void OtherReasons_DoNotDependOnTheTool()
        {
            FlightReadinessInput noGame = Ready();
            noGame.GameLoaded = false;
            noGame.SceneName = "MAINMENU";
            Assert.AreEqual(FlightReadiness.Judge(noGame, "get_flight"), FlightReadiness.Judge(noGame, "get_parts"));

            FlightReadinessInput noVessel = Ready();
            noVessel.HasActiveVessel = false;
            Assert.AreEqual(FlightReadiness.Judge(noVessel, "get_flight"), FlightReadiness.Judge(noVessel, "get_parts"));
        }

        [TestMethod]
        public void FlightNotReady_UsesTheCoreReason()
        {
            FlightReadinessInput input = Ready();
            input.CoreBlockReason = "flight scene is not ready";
            Assert.AreEqual("flight scene is not ready", FlightReadiness.Judge(input, "get_flight"));
        }

        [TestMethod]
        public void NoActiveVessel_IsNotReady()
        {
            FlightReadinessInput input = Ready();
            input.HasActiveVessel = false;
            StringAssert.Contains(FlightReadiness.Judge(input, "get_flight"), "no active vessel");
        }
    }
}
