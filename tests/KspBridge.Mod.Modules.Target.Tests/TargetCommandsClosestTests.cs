using KspBridge.Mod.Core;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System;
using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Modules.Target.Tests
{
    /// <summary>The closest approach in an answer, and when the flight plan is recomputed for it.</summary>
    [TestClass]
    public sealed class TargetCommandsClosestTests
    {
        private const uint OtherVessel = 2;
        private const double Now = 1000;
        private const double NodeUt = 1500;

        private static readonly TestOrbit Current = new TestOrbit(700000, 0);
        private static readonly TestOrbit StaleAfter = new TestOrbit(700000, 0.05, argumentDeg: 30);
        private static readonly TestOrbit FreshAfter = new TestOrbit(700000, 0.15, argumentDeg: 30);
        private static readonly TestOrbit TargetOrbit = new TestOrbit(900000, 0, argumentDeg: 100);

        /// <summary>
        /// A node whose orbit after it, as the game holds it, is stale until the flight plan is recomputed. The stale one, the
        /// fresh one and the current orbit come to the target at clearly different distances.
        /// </summary>
        private static FakeWorld World()
        {
            FakeWorld world = new FakeWorld
            {
                Now = Now,
                ActiveCraft = FakeWorld.Orbiting("Kerbin", Current),
                TargetCraft = FakeWorld.Orbiting("Kerbin", TargetOrbit),
                Current = FakeWorld.Targeted(TargetIdentity.Vessel(OtherVessel, "Station")),
                Recompute = nodes =>
                {
                    for (int i = 0; i < nodes.Count; i++)
                        nodes[i] = new NodeFacts(nodes[i].Ut, FreshAfter.Around("Kerbin"));
                },
            };
            world.Nodes.Add(new NodeFacts(NodeUt, StaleAfter.Around("Kerbin")));
            world.Vessels[OtherVessel] = false;
            return world;
        }

        private static Dictionary<string, object> Get(FakeWorld world, bool isPlanRunning = false)
            => new TargetCommands(world, isPlanRunning).Get();

        private static double Nearest(TestOrbit reference, double fromUt)
            => ClosestApproachTests.SampledMinimum(reference, TargetOrbit, fromUt, fromUt + reference.PeriodS.Value);

        private static void AssertClosestOn(Dictionary<string, object> answer, TestOrbit reference, double fromUt)
        {
            Assert.IsNull(answer["closest_unavailable"]);
            Dictionary<string, object> closest = (Dictionary<string, object>)answer["closest"];
            double ut = (double)closest["ut"];
            double sampled = Nearest(reference, fromUt);

            Assert.IsTrue(ut >= fromUt && ut <= fromUt + reference.PeriodS.Value);
            Assert.AreEqual(ut - Now, (double)closest["in_s"]);
            Assert.AreEqual(sampled, (double)closest["distance_m"], Math.Max(1, 0.001 * sampled));
            Assert.AreEqual((TargetOrbit.StateAt(ut).Velocity - reference.StateAt(ut).Velocity).Length,
                (double)closest["relative_speed_mps"]);
        }

        [TestMethod]
        public void TheOrbitsOfTheseTests_ComeToTheTargetAtDifferentDistances()
        {
            double[] distances = { Nearest(StaleAfter, NodeUt), Nearest(FreshAfter, NodeUt), Nearest(Current, Now) };

            foreach (double distance in distances)
                Assert.AreEqual(1, distances.Count(other => Math.Abs(other - distance) <= Math.Max(100, 0.01 * distance)),
                    string.Join(", ", distances));
        }

        [TestMethod]
        public void Get_UsesTheRecomputedOrbitAfterTheNodeAndTheCurrentOrbitWithoutNodes()
        {
            FakeWorld world = World();

            AssertClosestOn(Get(world), FreshAfter, NodeUt);
            Assert.AreEqual(1, world.Recomputes);

            world.Nodes.Clear();
            AssertClosestOn(Get(world), Current, Now);
            Assert.AreEqual(1, world.Recomputes);
        }

        [TestMethod]
        public void WhileAPlanRuns_GetUsesTheOrbitTheGameHolds()
        {
            FakeWorld world = World();

            AssertClosestOn(Get(world, isPlanRunning: true), StaleAfter, NodeUt);
            Assert.AreEqual(0, world.Recomputes);
        }

        [TestMethod]
        public void Set_RecomputesAfterSettingAndAnswersTheRecomputedOrbit()
        {
            FakeWorld world = World();
            world.Current = null;

            Dictionary<string, object> answer =
                new TargetCommands(world, isPlanRunning: false).Set(Json.ParseObject("{\"vessel_id\":2}"));

            CollectionAssert.AreEqual(new[] { "set", "recompute" }, world.Calls);
            AssertClosestOn(answer, FreshAfter, NodeUt);
        }

        [TestMethod]
        public void PortTarget_Recomputes()
        {
            FakeWorld world = World();
            world.Current = FakeWorld.Targeted(TargetIdentity.Port(OtherVessel, 10, 1, "Station"));
            world.TargetState = TargetStateFacts.Port(new Pose(TargetOrbit.StateAt(Now).Position,
                new Flight.Vec(1, 0, 0)), new Flight.Vec[0]);

            AssertClosestOn(Get(world), FreshAfter, NodeUt);
            Assert.AreEqual(1, world.Recomputes);
        }

        [TestMethod]
        public void NodeThatTheRecomputeRemoves_IsNotUsed()
        {
            FakeWorld world = World();
            world.Recompute = nodes => nodes.Clear();

            AssertClosestOn(Get(world), Current, Now);
        }

        [TestMethod]
        public void BodyTarget_AnswersItsReasonAndRecomputesNothing()
        {
            FakeWorld world = World();
            world.Current = FakeWorld.Targeted(TargetIdentity.Body("Mun"));

            Dictionary<string, object> answer = Get(world);

            Assert.IsNull(answer["closest"]);
            Assert.AreEqual("body_target", answer["closest_unavailable"]);
            Assert.AreEqual(0, world.Recomputes);
        }

        [TestMethod]
        public void NoTarget_RecomputesNothing()
        {
            FakeWorld world = World();
            world.Current = null;

            Get(world);
            new TargetCommands(world, isPlanRunning: false).Clear();

            CollectionAssert.AreEqual(new[] { "clear" }, world.Calls);
        }

        [TestMethod]
        public void RejectedSet_RecomputesNothing()
        {
            FakeWorld world = World();
            TargetCommands commands = new TargetCommands(world, isPlanRunning: false);

            Assert.ThrowsExactly<BridgeException>(() => commands.Set(Json.ParseObject("{\"vessel_id\":99}")));
            Assert.ThrowsExactly<BridgeException>(
                () => new TargetCommands(world, isPlanRunning: true).Set(Json.ParseObject("{\"vessel_id\":2}")));

            Assert.IsEmpty(world.Calls);
        }
    }
}
