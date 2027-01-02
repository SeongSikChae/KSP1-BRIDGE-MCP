using KspBridge.Mod.Core;
using Microsoft.VisualStudio.TestTools.UnitTesting;

namespace KspBridge.Mod.Modules.Warp.Tests
{
    [TestClass]
    public sealed class StepDescriptionTests
    {
        private const string ActiveOnly =
            "The plan's vessel must be the active vessel: when it is not, the step fails (step_failed), both at its start and " +
            "while it runs.";

        private const string RailsRule =
            "While another vessel's plan is running, the step goes on as where no rails warp is possible (a rails warp already " +
            "in effect goes down to rate 1, physics_rate still applies) and goes back to rails warp when no other plan runs.";

        [TestMethod]
        public void Warp_SaysActiveOnlyAndTheRailsRule()
        {
            string description = new WarpStepType(new EventLog(() => 0)).Describe();

            StringAssert.Contains(description, ActiveOnly);
            StringAssert.Contains(description, RailsRule);
        }

        private const string OtherVesselFlightRule =
            "Rails warp is ruled out the same way (blocked: other_vessel_flight) while a vessel that has had a plan and is not " +
            "the active one is flying within physics range and is burning or inside an atmosphere; a rails warp in effect goes " +
            "down to rate 1.";

        [TestMethod]
        public void TellsTheFlightBlock()
            => StringAssert.Contains(new WarpStepType(new EventLog(() => 0)).Describe(), OtherVesselFlightRule);

        private const string OrbitKeptRule =
            "it is kept when apoapsis and periapsis each differ between start and end by at most their orbit limit " +
            "(periapsis: 10 m; apoapsis: how far 0.01 m/s of speed at periapsis moves the apoapsis of the start orbit, " +
            "and never less than 10 m).";

        [TestMethod]
        public void Warp_TellsTheOrbitLimits()
        {
            string description = new WarpStepType(new EventLog(() => 0)).Describe();

            StringAssert.Contains(description, OrbitKeptRule);
            StringAssert.Contains(description, "changed by more than those limits");
            Assert.IsFalse(description.Contains("differ by at most 10 m"));
            Assert.IsFalse(description.Contains("more than 10 m"));
        }
    }
}
