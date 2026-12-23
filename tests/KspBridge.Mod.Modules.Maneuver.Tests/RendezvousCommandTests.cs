using KspBridge.Mod.Core;
using KspBridge.Mod.Modules.Flight;
using KspBridge.Mod.Modules.Maneuver;
using KspBridge.Mod.Modules.Target;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System;
using System.Linq;
using static KspBridge.Mod.Modules.Maneuver.Tests.TestData;

namespace KspBridge.Mod.Modules.Maneuver.Tests
{
    [TestClass]
    public sealed class RendezvousCommandTests
    {
        private const string NoTarget = "no target is set";
        private const string BodyTarget = "target is a celestial body";
        private const string OtherBody = "not in the same sphere of influence";
        private const string TargetSurface = "target vessel is on the surface";
        private const string OpenOrbit = "reference orbit is open";

        private static readonly string[] Reasons = { NoTarget, BodyTarget, OtherBody, TargetSurface, OpenOrbit };

        private static readonly (string Key, object Value)[] Goals = { ("intercept", true), ("closest", Args()) };

        /// <summary>The message of the bad_request a create_node with this goal and time ends in.</summary>
        private static string Refused(FakeRendezvousWorld world, (string Key, object Value) goal, string timeKey = "in_s",
            object time = null)
        {
            CreateNodeArgs args = NodeArgs.Create(Args((timeKey, time ?? 600.0), ("goal", Args(goal))));
            string message = Assert.ThrowsExactly<BridgeException>(() => new RendezvousCommand(world).Create(args)).Message;
            Assert.AreEqual(0, world.Added, "a node was added: " + message);
            return message;
        }

        private static CreateNodeArgs Closest(double distanceM = 100)
            => NodeArgs.Create(Args(("in_s", 600.0), ("goal", Args(("closest", Args(("distance_m", distanceM)))))));

        /// <summary>A closest goal that ends in a bad_request after its node was added; only the node from before stays.</summary>
        private static string Removed(FakeRendezvousWorld world)
        {
            FakeRendezvousWorld.FakeNode before = (FakeRendezvousWorld.FakeNode)world.AddNode(FakeRendezvousWorld.Now + 100);
            BridgeException refused = Assert.ThrowsExactly<BridgeException>(() => new RendezvousCommand(world).Create(Closest()));
            Assert.AreEqual("bad_request", refused.Code);
            Assert.AreEqual(2, world.Added, refused.Message);
            CollectionAssert.AreEqual(new[] { before }, world.Nodes);
            return refused.Message;
        }

        private static void AssertReason(FakeRendezvousWorld world, string reason, string timeKey = "in_s", object time = null)
        {
            foreach ((string Key, object Value) goal in Goals)
            {
                string message = Refused(world, goal, timeKey, time);
                CollectionAssert.AreEqual(new[] { reason }, Reasons.Where(message.Contains).ToArray(), goal.Key + ": " + message);
            }
        }

        [TestMethod]
        public void RefusesWithoutTarget()
        {
            AssertReason(new FakeRendezvousWorld { Target = null }, NoTarget);
        }

        [TestMethod]
        public void RefusesBodyTarget()
        {
            AssertReason(new FakeRendezvousWorld { Target = RendezvousTarget.Body() }, BodyTarget);
        }

        [TestMethod]
        public void RefusesTargetAroundAnotherBody()
        {
            AssertReason(new FakeRendezvousWorld { Target = RendezvousTarget.Craft(isSameBody: false, isOnSurface: false) }, OtherBody);
        }

        [TestMethod]
        public void RefusesLandedTarget()
        {
            AssertReason(new FakeRendezvousWorld { Target = RendezvousTarget.Craft(isSameBody: true, isOnSurface: true) }, TargetSurface);
        }

        [TestMethod]
        public void RefusesOpenReferenceOrbitBeforeTheTime()
        {
            foreach (double eccentricity in new[] { 1.0, 1.5 })
            {
                FakeRendezvousWorld world = new FakeRendezvousWorld { Reference = FakeRendezvousWorld.Orbit(eccentricity) };
                AssertReason(world, OpenOrbit);
                AssertReason(world, OpenOrbit, "at", "apoapsis");
            }
        }

        [TestMethod]
        public void RefusesWithoutReferenceOrbitAsAnotherSphereOfInfluence()
        {
            FakeRendezvousWorld world = new FakeRendezvousWorld { Reference = null, LastNodeUt = FakeRendezvousWorld.Now + 100 };
            AssertReason(world, OtherBody);
        }

        [TestMethod]
        public void GivesTheFirstReasonThatApplies()
        {
            FakeRendezvousWorld world = new FakeRendezvousWorld
            {
                Target = null,
                Reference = FakeRendezvousWorld.Orbit(1.5),
                ActiveOnSurface = true,
            };
            AssertReason(world, NoTarget);
            world.Target = RendezvousTarget.Body();
            AssertReason(world, BodyTarget);
            world.Target = RendezvousTarget.Craft(isSameBody: false, isOnSurface: true);
            AssertReason(world, OtherBody);
            world.Target = RendezvousTarget.Craft(isSameBody: true, isOnSurface: true);
            AssertReason(world, TargetSurface);
            world.Target = RendezvousTarget.Craft(isSameBody: true, isOnSurface: false);
            AssertReason(world, OpenOrbit);
        }

        [TestMethod]
        public void RefusesActiveVesselOnTheSurface()
        {
            FakeRendezvousWorld world = new FakeRendezvousWorld { ActiveOnSurface = true };
            foreach ((string Key, object Value) goal in Goals)
                StringAssert.Contains(Refused(world, goal), "the vessel is landed, splashed or on the launch pad");
        }

        [TestMethod]
        public void RefusesClosestTimeNotAfterTheLastNode()
        {
            FakeRendezvousWorld world = new FakeRendezvousWorld { LastNodeUt = FakeRendezvousWorld.Now + 500 };
            StringAssert.Contains(Refused(world, Goals[1], "ut", FakeRendezvousWorld.Now + 100), "is not after the last node");
        }

        [TestMethod]
        public void RefusesClosestTimeNotAfterNow()
        {
            FakeRendezvousWorld world = new FakeRendezvousWorld();
            StringAssert.Contains(Refused(world, Goals[1], "ut", FakeRendezvousWorld.Now - 100), "is not after now");
        }

        private static CreateNodeArgs Intercept(string timeKey = "in_s", double time = 600)
            => NodeArgs.Create(Args((timeKey, time), ("goal", Args(("intercept", true)))));

        /// <summary>An intercept goal that ends in a bad_request after its node was added; no node stays.</summary>
        private static string RemovedIntercept(FakeRendezvousWorld world)
        {
            BridgeException refused =
                Assert.ThrowsExactly<BridgeException>(() => new RendezvousCommand(world).Create(Intercept()));
            Assert.AreEqual("bad_request", refused.Code);
            Assert.AreEqual(1, world.Added, refused.Message);
            Assert.AreEqual(0, world.Nodes.Count);
            return refused.Message;
        }

        [TestMethod]
        public void AddsAProgradeNodeForAnInterceptGoal()
        {
            FakeRendezvousWorld world = new FakeRendezvousWorld();

            new RendezvousCommand(world).Create(Intercept());

            FakeRendezvousWorld.FakeNode node = world.Nodes.Single();
            Assert.IsTrue(node.Ut >= FakeRendezvousWorld.Now + 600);
            Assert.AreEqual(0, node.RadialMps);
            Assert.AreEqual(0, node.NormalMps);
            TestConic after = world.OrbitAfter(node);
            Assert.IsTrue(after.Closest(world.TargetOrbit, node.Ut, node.Ut + after.PeriodS.Value, out _) <= 10000);
        }

        [TestMethod]
        public void PlacesAnInterceptNodeAfterTheLastNodeWhenItsSearchStartsBefore()
        {
            FakeRendezvousWorld world = new FakeRendezvousWorld { LastNodeUt = FakeRendezvousWorld.Now + 3000 };

            new RendezvousCommand(world).Create(Intercept("ut", FakeRendezvousWorld.Now + 60));

            Assert.IsTrue(world.Nodes.Single().Ut > FakeRendezvousWorld.Now + 3000);
        }

        [TestMethod]
        public void PlansAnInterceptAcrossPlanesLessThanOneDegreeApart()
        {
            FakeRendezvousWorld world = new FakeRendezvousWorld
            {
                TargetOrbit = TestConic.Circle(130000, 0.3, FakeRendezvousWorld.Now, inclinationDeg: 0.999),
            };

            new RendezvousCommand(world).Create(Intercept());

            Assert.AreEqual(1, world.Nodes.Count);
        }

        [TestMethod]
        [DataRow(1.001, "by 1.001°")]
        [DataRow(5, "by 5°")]
        [DataRow(180, "by 180°")]
        public void RefusesAnInterceptAcrossPlanesMoreThanOneDegreeApart(double inclinationDeg, string angle)
        {
            FakeRendezvousWorld world = new FakeRendezvousWorld
            {
                TargetOrbit = TestConic.Circle(130000, 0.3, FakeRendezvousWorld.Now, inclinationDeg),
            };

            string message = Refused(world, Goals[0]);

            StringAssert.Contains(message, "orbit plane differs");
            StringAssert.Contains(message, angle);
        }

        [TestMethod]
        public void RefusesAnInterceptAcrossEqualInclinationsWithDifferentNodes()
        {
            // Both inclined 30° to the xy plane, their ascending nodes apart so that the two planes are 5° apart.
            double turn = 2 * Math.Asin(Math.Sin(2.5 * Math.PI / 180) / Math.Sin(30 * Math.PI / 180));
            Vec Turned(Vec v) => new Vec(v.X * Math.Cos(turn) - v.Y * Math.Sin(turn), v.X * Math.Sin(turn) + v.Y * Math.Cos(turn), v.Z);
            OrbitState state = TestConic.Circle(130000, 0.3, FakeRendezvousWorld.Now, inclinationDeg: 30)
                .StateAt(FakeRendezvousWorld.Now);
            FakeRendezvousWorld world = new FakeRendezvousWorld
            {
                ActiveOrbit = TestConic.Circle(100000, 0, FakeRendezvousWorld.Now, inclinationDeg: 30),
                TargetOrbit = TestConic.Through(new OrbitState(Turned(state.Position), Turned(state.Velocity)),
                    FakeRendezvousWorld.Now),
            };

            StringAssert.Contains(Refused(world, Goals[0]), "by 5°");
        }

        [TestMethod]
        public void RefusesAnInterceptWithoutATimeLeftInItsWindow()
        {
            FakeRendezvousWorld world = new FakeRendezvousWorld { Reference = FakeRendezvousWorld.Orbit(0) };
            world.Reference.End = SegmentEnd.Escape;
            world.Reference.EndUt = FakeRendezvousWorld.Now + 500;

            StringAssert.Contains(Refused(world, Goals[0]), "no prograde burn in the search window");
        }

        [TestMethod]
        public void RefusesATargetInsideTheAtmosphereWithoutAddingAnInterceptNode()
        {
            FakeRendezvousWorld world = new FakeRendezvousWorld
            {
                TargetOrbit = TestConic.Circle(50000, 0.3, FakeRendezvousWorld.Now),
            };

            StringAssert.Contains(Refused(world, Goals[0]), "no prograde burn in the search window");
        }

        [TestMethod]
        public void RemovesAnInterceptNodeThatPassesTooFar()
        {
            FakeRendezvousWorld world = new FakeRendezvousWorld();
            // The same orbit as the target's, 12 km ahead of it.
            world.After = node => new NodeAfter(
                FakeRendezvousWorld.Track(TestConic.Circle(130000, 0.3 + 12000.0 / 730000, FakeRendezvousWorld.Now)),
                FakeRendezvousWorld.Track(world.TargetOrbit), isAroundTargetBody: true);

            StringAssert.Contains(RemovedIntercept(world), "more than 10000 m");
        }

        [TestMethod]
        public void RemovesAnInterceptNodeWhosePathGoesLowBeforeTheClosestApproach()
        {
            // Apoapsis 200 km and periapsis 50 km; the target on the same orbit is nearest at the apoapsis, past the periapsis.
            double eccentricity = 150000.0 / 1450000;
            double period = TestConic.Of(650000, eccentricity).PeriodS.Value;
            FakeRendezvousWorld world = new FakeRendezvousWorld();
            world.After = node =>
            {
                // At the apoapsis 120 s before the node.
                double apoapsisUt = node.Ut - 120;
                double periapsisUt = apoapsisUt - period / 2;
                TestConic orbit = TestConic.Of(650000, eccentricity, periapsisUt: periapsisUt);
                double lag = 100 / orbit.StateAt(apoapsisUt).Velocity.Length;
                return new NodeAfter(FakeRendezvousWorld.Track(orbit),
                    FakeRendezvousWorld.Track(TestConic.Of(650000, eccentricity, periapsisUt: periapsisUt - lag)),
                    isAroundTargetBody: true);
            };

            StringAssert.Contains(RemovedIntercept(world), "below the atmosphere or terrain");
        }

        [TestMethod]
        public void AddsTheNodeOfAClosestGoal()
        {
            FakeRendezvousWorld world = new FakeRendezvousWorld();

            new RendezvousCommand(world).Create(Closest());

            FakeRendezvousWorld.FakeNode node = world.Nodes.Single();
            Assert.AreEqual(FakeRendezvousWorld.Now + 600, node.Ut);
            TestConic after = world.OrbitAfter(node);
            Assert.AreEqual(100, after.Closest(world.TargetOrbit, node.Ut, node.Ut + after.PeriodS.Value, out _), 1);
        }

        [TestMethod]
        public void RefusesADistanceNoDeltaVGivesWithoutAddingANode()
        {
            FakeRendezvousWorld world = new FakeRendezvousWorld();
            CreateNodeArgs args = Closest(100000000);

            string message = Assert.ThrowsExactly<BridgeException>(() => new RendezvousCommand(world).Create(args)).Message;

            StringAssert.Contains(message, "no delta-v at this node time brings the closest approach to 100000000 m");
            Assert.AreEqual(0, world.Added);
        }

        [TestMethod]
        public void RefusesATargetReachedOnlyThroughTheAtmosphereWithoutAddingANode()
        {
            FakeRendezvousWorld world = new FakeRendezvousWorld
            {
                TargetOrbit = TestConic.Circle(50000, 0.3, FakeRendezvousWorld.Now),
            };

            string message = Refused(world, ("closest", Args(("distance_m", 100.0))));

            StringAssert.Contains(message, "no delta-v at this node time");
        }

        [TestMethod]
        public void RemovesANodeTheGameGivesNoOrbitAfter()
        {
            Assert.AreEqual(NodeInfo.NoAfterReason, Removed(new FakeRendezvousWorld { After = node => null }));
        }

        [TestMethod]
        public void RemovesANodeWithAnOpenOrbitAfterIt()
        {
            FakeRendezvousWorld world = new FakeRendezvousWorld();
            world.After = node => new NodeAfter(FakeRendezvousWorld.Track(TestConic.Of(700000, 1.2)),
                FakeRendezvousWorld.Track(world.TargetOrbit), isAroundTargetBody: true);

            StringAssert.Contains(Removed(world), "is open");
        }

        [TestMethod]
        public void RemovesANodeWhoseOrbitGoesAroundAnotherBody()
        {
            FakeRendezvousWorld world = new FakeRendezvousWorld();
            world.After = node => new NodeAfter(FakeRendezvousWorld.Track(world.OrbitAfter(node)),
                FakeRendezvousWorld.Track(world.TargetOrbit), isAroundTargetBody: false);

            StringAssert.Contains(Removed(world), "another body");
        }

        [TestMethod]
        public void RemovesANodeThatMissesTheDistance()
        {
            FakeRendezvousWorld world = new FakeRendezvousWorld();
            // The same orbit as the target's, 150 m ahead of it.
            world.After = node => new NodeAfter(
                FakeRendezvousWorld.Track(TestConic.Circle(130000, 0.3 + 150.0 / 730000, FakeRendezvousWorld.Now)),
                FakeRendezvousWorld.Track(world.TargetOrbit), isAroundTargetBody: true);

            StringAssert.Contains(Removed(world), "150 m, not 100 m");
        }

        [TestMethod]
        public void RemovesANodeWhosePathGoesLowBeforeTheClosestApproach()
        {
            // Apoapsis 200 km and periapsis 50 km; the target on the same orbit is nearest at the apoapsis, past the periapsis.
            double eccentricity = 150000.0 / 1450000;
            double period = TestConic.Of(650000, eccentricity).PeriodS.Value;
            // At the apoapsis 120 s before the node, which is 600 s from now.
            double apoapsisUt = FakeRendezvousWorld.Now + 480;
            double periapsisUt = apoapsisUt - period / 2;
            TestConic orbit = TestConic.Of(650000, eccentricity, periapsisUt: periapsisUt);
            // Seconds apart that make the distance at the apoapsis 100 m.
            double lag = 100 / orbit.StateAt(apoapsisUt).Velocity.Length;
            TestConic target = TestConic.Of(650000, eccentricity, periapsisUt: periapsisUt - lag);
            FakeRendezvousWorld world = new FakeRendezvousWorld();
            world.After = node => new NodeAfter(FakeRendezvousWorld.Track(orbit), FakeRendezvousWorld.Track(target),
                isAroundTargetBody: true);

            StringAssert.Contains(Removed(world), "below the atmosphere or terrain");
        }

        [TestMethod]
        public void RemovesTheNodeWhenReadingItFails()
        {
            FakeRendezvousWorld world = new FakeRendezvousWorld
            {
                After = node => throw new InvalidOperationException("no patch"),
            };

            StringAssert.Contains(Removed(world), "no patch");
        }
    }
}
