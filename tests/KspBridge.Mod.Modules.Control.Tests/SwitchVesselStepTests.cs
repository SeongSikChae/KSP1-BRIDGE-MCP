using KspBridge.Mod.Core;
using KspBridge.Mod.Core.Tests;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Control.Tests
{
    [TestClass]
    public sealed class SwitchVesselStepTests
    {
        private const uint BoosterPart = 10;
        private const uint UpperPart = 20;
        private const uint ProbePart = 30;

        private readonly FakePlanWorld planWorld = new FakePlanWorld();
        private double ut;
        private FakeSwitchVesselWorld switchWorld;
        private Coordinator coordinator;
        private FakePlanVessel booster;
        private FakePlanVessel upper;
        private FakePlanVessel probe;

        [TestInitialize]
        public void Init()
        {
            switchWorld = new FakeSwitchVesselWorld(planWorld);
            StepRegistry registry = new StepRegistry();
            registry.Add(new SwitchVesselStepType(switchWorld));
            registry.Add(new EndlessStepType());
            coordinator = new Coordinator(registry, new EventLog(() => ut), () => ut, planWorld, () => null, () => 1);
            booster = planWorld.AddVessel("booster", BoosterPart);
            upper = planWorld.AddVessel("upper", UpperPart);
            probe = planWorld.AddVessel("probe", ProbePart);
            planWorld.Active = booster;
        }

        private Dictionary<string, object> Submit(uint targetPart, uint? planPart = null)
        {
            string plan = "{\"steps\":[{\"type\":\"switch_vessel\",\"params\":{\"part_id\":" + targetPart + "}}]"
                + (planPart.HasValue ? ",\"part_id\":" + planPart.Value : "") + "}";
            return coordinator.Submit(Json.ParseObject(plan), replace: false);
        }

        private void Frame()
        {
            ut += 0.02;
            coordinator.FixedUpdate();
        }

        // R03-A9
        [TestMethod]
        [DataRow(BoosterPart, UpperPart, DisplayName = "active plan vessel, another target")]
        [DataRow(UpperPart, UpperPart, DisplayName = "inactive plan vessel as the target")]
        [DataRow(UpperPart, ProbePart, DisplayName = "inactive plan vessel, another target")]
        public void MakesThePartsVesselActive_AndCompletesOnTheSameFrame(uint planPart, uint targetPart)
        {
            Submit(targetPart, planPart);

            Frame();

            string target = planWorld.FindByPart(targetPart).Name;
            CollectionAssert.AreEqual(new[] { "switch " + target }, switchWorld.Calls);
            Assert.AreEqual(target, planWorld.Active.Name);
            Assert.AreEqual("completed", coordinator.LastSummary["state"]);
        }

        // R03-A10
        [TestMethod]
        public void AlreadyActive_CompletesWithoutChange()
        {
            switchWorld.Landed.Add(booster);
            Submit(BoosterPart);

            Frame();

            Assert.AreEqual(0, switchWorld.Calls.Count);
            Assert.AreSame(booster, planWorld.Active);
            Assert.AreEqual("completed", coordinator.LastSummary["state"]);
        }

        // R03-A11
        [TestMethod]
        [DataRow(99u, "no loaded vessel has the part 99", DisplayName = "no such part")]
        [DataRow(40u, "no loaded vessel has the part 40", DisplayName = "part of an unloaded vessel")]
        [DataRow(ProbePart, "the vessel with the part 30 is not the player's", DisplayName = "not the player's vessel")]
        public void MissingOrNotOwned_FailsOnlyThatPlan(uint targetPart, string why)
        {
            planWorld.AddVessel("unloaded", 40);
            planWorld.DestroyPart(40);
            switchWorld.NotOwned.Add(probe);
            switchWorld.Landed.Add(booster);
            coordinator.Submit(Json.ParseObject("{\"steps\":[{\"type\":\"endless\"}],\"part_id\":" + UpperPart + "}"), replace: false);
            Submit(targetPart);

            Frame();

            Assert.AreEqual(EndReasons.StepFailed, coordinator.LastSummary["end_reason"]);
            StringAssert.Contains((string)coordinator.LastSummary["end_detail"], why);
            Assert.AreEqual(0, switchWorld.Calls.Count);
            Assert.AreSame(booster, planWorld.Active);
            Assert.IsNotNull(coordinator.RunningPlanOn(upper.Id));
        }

        // R03-A11
        [TestMethod]
        [DataRow("{}")]
        [DataRow("{\"part_id\":null}")]
        [DataRow("{\"part_id\":-1}")]
        [DataRow("{\"part_id\":4294967296}")]
        [DataRow("{\"part_id\":1.5}")]
        [DataRow("{\"part_id\":\"20\"}")]
        public void BadPartId_IsRefusedAtSubmit(string parameters)
        {
            Dictionary<string, object> plan =
                Json.ParseObject("{\"steps\":[{\"type\":\"switch_vessel\",\"params\":" + parameters + "}]}");

            BridgeException error = Assert.ThrowsExactly<BridgeException>(() => coordinator.Submit(plan, replace: false));

            Assert.AreEqual("bad_request", error.Code);
            StringAssert.Contains(error.Message, "part_id");
        }

        // R03-A13
        [TestMethod]
        public void LandedPreviousVessel_GoesOnRailsBeforeTheSwitch()
        {
            switchWorld.Landed.Add(booster);
            switchWorld.DistanceLeftBehindM = 300000;
            Submit(UpperPart);

            Frame();
            Frame();

            CollectionAssert.AreEqual(new[] { "rails booster", "switch upper" }, switchWorld.Calls);
            Assert.AreEqual(EndReasons.Completed, coordinator.LastSummary["end_reason"]);
        }

        // R03-A27
        [TestMethod]
        public void Description_TellsInputsFailuresAndWhatStaysBehind()
        {
            string description = new SwitchVesselStepType(switchWorld).Describe();

            StringAssert.Contains(description, "params.part_id (required)");
            StringAssert.Contains(description, "no loaded vessel has the part");
            StringAssert.Contains(description, "not the player's");
            StringAssert.Contains(description,
                "A landed vessel left behind is soon unloaded, so make this the last step of that vessel's plan.");
            StringAssert.Contains(description,
                "A vessel that is still flying when it is left behind may have no terrain around it.");
        }

        /// <summary>
        /// Shows the loaded vessels of a FakePlanWorld, moves its active vessel and records the calls that change the game, in
        /// order.
        /// </summary>
        private sealed class FakeSwitchVesselWorld : ISwitchVesselWorld
        {
            private readonly FakePlanWorld vessels;

            public FakeSwitchVesselWorld(FakePlanWorld vessels) => this.vessels = vessels;

            public List<string> Calls { get; } = new List<string>();
            public HashSet<FakePlanVessel> Landed { get; } = new HashSet<FakePlanVessel>();
            public HashSet<FakePlanVessel> NotOwned { get; } = new HashSet<FakePlanVessel>();

            /// <summary>Set to put the previous active vessel out of physics range on a switch.</summary>
            public double? DistanceLeftBehindM { get; set; }

            public ISwitchVessel Active => new FakeSwitchVessel(this, vessels.Active);

            public ISwitchVessel FindByPart(uint partId)
                => vessels.FindByPart(partId) is FakePlanVessel vessel ? new FakeSwitchVessel(this, vessel) : null;

            private sealed class FakeSwitchVessel : ISwitchVessel
            {
                private readonly FakeSwitchVesselWorld world;
                private readonly FakePlanVessel vessel;

                public FakeSwitchVessel(FakeSwitchVesselWorld world, FakePlanVessel vessel)
                {
                    this.world = world;
                    this.vessel = vessel;
                }

                public bool IsActive => ReferenceEquals(vessel, world.vessels.Active);

                public bool Owned => !world.NotOwned.Contains(vessel);

                public bool Landed => world.Landed.Contains(vessel);

                public void GoOnRails() => world.Calls.Add("rails " + vessel.Name);

                public void MakeActive()
                {
                    world.Calls.Add("switch " + vessel.Name);
                    world.vessels.Active.OutOfRangeDistanceM = world.DistanceLeftBehindM;
                    world.vessels.Active = vessel;
                }
            }
        }

        private sealed class EndlessStepType : IStepType
        {
            public string Name => "endless";

            public string Describe() => "Never ends.";

            public IStepRun Create(Dictionary<string, object> parameters) => new EndlessRun();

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
}
