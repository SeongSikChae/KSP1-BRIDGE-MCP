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
    }
}
