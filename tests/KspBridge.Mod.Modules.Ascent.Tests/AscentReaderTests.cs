using KspBridge.Mod.Modules.Ascent;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System;
using System.Collections.Generic;
using System.Linq;
using System.Reflection;
using System.Runtime.Serialization;
using static KspBridge.Mod.Modules.Ascent.Tests.Readings;

namespace KspBridge.Mod.Modules.Ascent.Tests
{
    /// <summary>
    /// Reads fake parts built without Unity. Each part also gets the Part.separationIndex the game would write, which is not
    /// the stage that drops it when a docking port or several separators are on the way to the root.
    /// </summary>
    [TestClass]
    public sealed class AscentReaderTests
    {
        private const BindingFlags Hidden = BindingFlags.Instance | BindingFlags.Public | BindingFlags.NonPublic;

        [TestMethod]
        public void SeparationMotors_DoNotHoldSpentBoosters()
        {
            foreach (bool lit in new[] { false, true })
            {
                AscentReading r = Read(Boosters(Engine(ignited: true, flameout: true), Motor(lit)).Parts);

                Assert.AreEqual(3, r.Engines.Count);
                Assert.AreEqual(StageReason.BoostersOut, StageRule.Judge(true, true, 2, r.Engines), "motor lit: " + lit);
            }
        }

        [TestMethod]
        public void Stage_WaitsForDroppedEnginesAndIgnoresLoneSeparationMotors()
        {
            foreach (bool lit in new[] { true, false })
            {
                AscentReading busy = Read(Boosters(Engine(ignited: lit), Motor(false)).Parts);
                Assert.AreEqual(StageReason.None, StageRule.Judge(true, true, 2, busy.Engines), "booster lit: " + lit);

                AscentReading lone = Read(Boosters(null, Motor(lit)).Parts);
                Assert.AreEqual(StageReason.None, StageRule.Judge(true, true, 2, lone.Engines), "lone motor lit: " + lit);
            }
        }

        [TestMethod]
        public void BurningSeparationMotor_IsNoRunningEngine()
        {
            foreach (bool lit in new[] { false, true })
            {
                AscentReading r = Read(EnginesOut(lit, Engine()).Parts);
                Assert.AreEqual(StageReason.NoRunningEngine, StageRule.Judge(true, true, 1, r.Engines), "motor lit: " + lit);
                Assert.IsFalse(StageRule.Exhausted(true, true, 1, r.Engines), "motor lit: " + lit);

                AscentReading last = Read(EnginesOut(lit).Parts);
                Assert.AreEqual(StageReason.None, StageRule.Judge(true, true, 1, last.Engines), "motor lit: " + lit);
                Assert.IsTrue(StageRule.Exhausted(true, true, 1, last.Engines), "motor lit: " + lit);
            }
        }

        [TestMethod]
        public void DockedUpperStage_IsStagedAfterTheLowerStage()
        {
            FakeShip ship = new FakeShip();
            Part pod = ship.Add(null, 0, -1);
            Part port = ship.Add(pod, 0, 0, Port(pod, stagingEnabled: false));
            Part tank = ship.Add(port, 0, 0);
            Part upper = ship.Add(tank, 0, 0, Engine());
            Part decoupler = ship.Add(upper, 1, 1, Decoupler<ModuleDecouple>(upper));
            Part coreTank = ship.Add(decoupler, 1, 1);
            ship.Add(coreTank, 2, 1, Engine(ignited: true, flameout: true));

            AscentReading docked = Read(ship.Parts);
            Assert.IsFalse(StageRule.Exhausted(true, true, 1, docked.Engines));
            Assert.AreEqual(StageReason.NoRunningEngine, StageRule.Judge(true, true, 1, docked.Engines));

            AscentReading separated = Read(new[] { pod, port, tank, upper });
            Assert.IsFalse(StageRule.Exhausted(true, true, 0, separated.Engines));
            Assert.AreEqual(StageReason.NoRunningEngine, StageRule.Judge(true, true, 0, separated.Engines));
        }

        [TestMethod]
        public void StageDrops_FollowTheSeparators()
        {
            // No separator on the way.
            FakeShip ship = new FakeShip();
            Part pod = ship.Add(null, 0, -1);
            ship.Add(pod, 6, -1, Engine());
            AssertDrop("no separator", ship, -1);

            // Two decouplers: the higher number wins, wherever it is. The game keeps the one nearest to the engine.
            foreach ((int near, int far) in new[] { (4, 2), (2, 4) })
            {
                ship = new FakeShip();
                pod = ship.Add(null, 0, -1);
                Part first = ship.Add(pod, near, near, Decoupler<ModuleDecouple>(pod));
                Part tank = ship.Add(first, 0, near);
                Part second = ship.Add(tank, far, far, Decoupler<ModuleDecouple>(tank));
                ship.Add(second, 6, far, Engine());
                AssertDrop("decouplers " + near + ", " + far, ship, 4);
            }

            // Staging off.
            ship = new FakeShip();
            pod = ship.Add(null, 0, -1);
            ship.Add(ship.Add(pod, 2, 0, Decoupler<ModuleDecouple>(pod, stagingEnabled: false)), 6, 0, Engine());
            AssertDrop("decoupler with staging disabled", ship, -1);

            ship = new FakeShip();
            pod = ship.Add(null, 0, -1);
            ship.Add(ship.Add(pod, 2, 2, Decoupler<ModuleDecouple>(pod, staged: false)), 6, 2, Engine());
            AssertDrop("decoupler not staged", ship, -1);

            ship = new FakeShip();
            pod = ship.Add(null, 0, -1);
            ship.Add(ship.Add(pod, 0, 0, Port(pod, stagingEnabled: false)), 6, 0, Engine());
            AssertDrop("docking port with staging disabled", ship, -1);

            // A staged docking port, its node on the child and on the parent.
            ship = new FakeShip();
            pod = ship.Add(null, 0, -1);
            ModuleDockingNode downward = Port(null);
            Part port = ship.Add(pod, 3, 3, downward);
            downward.referenceNode.attachedPart = ship.Add(port, 6, 3, Engine());
            AssertDrop("docking port above the engine", ship, 3);

            ship = new FakeShip();
            pod = ship.Add(null, 0, -1);
            port = ship.Add(pod, 3, 3, Port(pod));
            ship.Add(ship.Add(port, 0, 3), 6, 3, Engine());
            AssertDrop("docking port on its parent", ship, 3);

            // Nothing on the node.
            ship = new FakeShip();
            pod = ship.Add(null, 0, -1);
            ship.Add(ship.Add(pod, 2, 2, Decoupler<ModuleDecouple>(null)), 6, 2, Engine());
            AssertDrop("decoupler with an empty node", ship, -1);

            ship = new FakeShip();
            pod = ship.Add(null, 0, -1);
            ship.Add(ship.Add(pod, 3, 3, Port(null)), 6, 3, Engine());
            AssertDrop("docking port with an empty node", ship, -1);

            // The engine is on the decoupler, which keeps its side.
            ship = new FakeShip();
            pod = ship.Add(null, 0, -1);
            ModuleDecouple below = Decoupler<ModuleDecouple>(null);
            Part separator = ship.Add(pod, 6, 6, below, Engine());
            below.ExplosiveNode.attachedPart = ship.Add(separator, 0, 6);
            AssertDrop("engine on a decoupler that drops its child", ship, -1);

            // Omni decoupler.
            ship = new FakeShip();
            pod = ship.Add(null, 0, -1);
            ship.Add(ship.Add(pod, 2, 2, Omni()), 6, 2, Engine());
            AssertDrop("child of an omni decoupler", ship, 2);

            ship = new FakeShip();
            pod = ship.Add(null, 0, -1);
            ship.Add(pod, 2, 2, Omni(), Engine());
            // The engine lights with the stage that drops it, so it is not usable.
            AssertDrop("engine on an omni decoupler", ship, 2, usable: false);

            ship = new FakeShip();
            ship.Add(ship.Add(null, 2, 2, Omni()), 6, 2, Engine());
            AssertDrop("child of a root omni decoupler", ship, 2);

            ship = new FakeShip();
            ship.Add(null, 2, 2, Omni(), Engine());
            AssertDrop("engine on a root omni decoupler", ship, -1);

            // A service module that detaches nothing.
            ship = new FakeShip();
            pod = ship.Add(null, 0, -1);
            ship.Add(ship.Add(pod, 3, 3, new ModuleServiceModule()), 6, 3, Engine());
            AssertDrop("service module", ship, -1);
        }

        [TestMethod]
        public void CircularizeEstimate_UsesTheMassLeftAfterStaging()
        {
            FakeShip ship = new FakeShip();
            Part pod = ship.Add(null, 0, -1);
            Part port = ship.Add(pod, 0, 0, Port(pod, stagingEnabled: false));
            Part tank = ship.Add(port, 0, 0);
            Part upper = ship.Add(tank, 0, 0, Engine());
            Part decoupler = ship.Add(upper, 1, 1, Decoupler<ModuleDecouple>(upper));
            Part coreTank = ship.Add(decoupler, 1, 1);
            Part core = ship.Add(coreTank, 2, 1, Engine(ignited: true, flameout: true));
            Part motor = ship.Add(tank, 1, 0, Motor(false));
            pod.mass = 1;
            port.mass = 0.5f;
            tank.mass = 0.25f;
            AddTonneOfPropellant(tank);
            upper.mass = 0.5f;
            decoupler.mass = 0.04f;
            coreTank.mass = 2;
            core.mass = 1.5f;
            motor.mass = 0.1f;

            AscentReading r = Orbit(80000, 100, ut: 1000);
            r.OnActiveVessel = false;
            r.ApA = 80000;
            r.SemiMajorAxis = 400000;
            r.TimeToAp = 200;
            r.Stages = null;
            r.Mass = 25;
            r.Thrust = 0;
            r.MaxThrustVac = 0;
            r.NextStage = 1;
            r.Engines.Clear();
            AscentReader.ReadEngines(ship.Parts, r,
                (part, engine) => engine.nonThrustMotor ? new EngineValues(20, 1500, true) : new EngineValues(60, 3400, true));

            CircularizeLogic logic = new CircularizeLogic(new CircularizeArgs { ToleranceMps = 0.5 });
            logic.Tick(r);

            double rAp = KerbinRadius + 80000;
            double dv = Math.Sqrt(KerbinGm / rAp) - Math.Sqrt(KerbinGm * (2 / rAp - 1 / r.SemiMajorAxis));
            // 3.35 t stay: pod, port, upper tank with its propellant, upper engine and separation motor.
            Assert.AreEqual(3.35 * 3400 * (1 - Math.Exp(-dv / 3400)) / 60, logic.BurnSeconds.Value, 1e-6);
        }

        /// <summary>
        /// Pod, upper engine (stage 0), decoupler (1), core tank; on the tank the core engine (3) and a side decoupler (2) with a
        /// booster (3) that carries a separation motor (2). The core engine runs.
        /// </summary>
        private static FakeShip Boosters(ModuleEngines booster, ModuleEngines motor)
        {
            FakeShip ship = new FakeShip();
            Part pod = ship.Add(null, 0, -1);
            Part upper = ship.Add(pod, 0, -1, Engine());
            Part decoupler = ship.Add(upper, 1, 1, Decoupler<ModuleDecouple>(upper));
            Part coreTank = ship.Add(decoupler, 1, 1);
            ship.Add(coreTank, 3, 1, Engine(ignited: true));
            Part side = ship.Add(coreTank, 2, 2, Decoupler<ModuleAnchoredDecoupler>(coreTank));
            // == would call the module built without the game null.
            Part boosterPart = ship.Add(side, 3, 2, booster is null ? new PartModule[0] : new PartModule[] { booster });
            ship.Add(boosterPart, 2, 2, motor);
            return ship;
        }

        /// <summary>A separation motor that stays, an upper stage with <paramref name="upperModules"/> and a flamed-out core.</summary>
        private static FakeShip EnginesOut(bool motorLit, params PartModule[] upperModules)
        {
            FakeShip ship = new FakeShip();
            Part pod = ship.Add(null, 0, -1);
            ship.Add(pod, 1, -1, Motor(motorLit));
            Part upper = ship.Add(pod, 0, -1, upperModules);
            Part decoupler = ship.Add(upper, 1, 1, Decoupler<ModuleDecouple>(upper));
            ship.Add(decoupler, 2, 1, Engine(ignited: true, flameout: true));
            return ship;
        }

        private static AscentReading Read(IReadOnlyList<Part> parts)
        {
            AscentReading r = new AscentReading { OnActiveVessel = true };
            AscentReader.ReadEngines(parts, r, (part, engine) => new EngineValues(60, 3400, true));
            return r;
        }

        /// <summary>The first engine read is dropped by stage <paramref name="expected"/> (-1: never).</summary>
        private static void AssertDrop(string name, FakeShip ship, int expected, bool usable = true)
        {
            EngineInfo engine = Read(ship.Parts).Engines[0];
            Assert.AreEqual(expected, engine.Separation, name);
            Assert.AreEqual(usable, StageRule.Usable(engine, 6), name);
            if (expected < 0)
                return;
            Assert.IsTrue(StageRule.Dropped(engine, expected), name);
            Assert.IsFalse(StageRule.Dropped(engine, expected + 1), name);
        }

        private static ModuleEngines Engine(bool ignited = false, bool flameout = false)
        {
            // The constructor needs the running game.
            ModuleEngines engine = (ModuleEngines)FormatterServices.GetUninitializedObject(typeof(ModuleEngines));
            engine.EngineIgnited = ignited;
            engine.flameout = flameout;
            return engine;
        }

        private static ModuleEngines Motor(bool lit)
        {
            ModuleEngines motor = Engine(ignited: lit);
            motor.nonThrustMotor = true;
            return motor;
        }

        private static T Decoupler<T>(Part onNode, bool stagingEnabled = true, bool staged = true) where T : ModuleDecouplerBase, new()
        {
            T decoupler = new T();
            decoupler.stagingEnabled = stagingEnabled;
            decoupler.staged = staged;
            decoupler.ExplosiveNode = new AttachNode { attachedPart = onNode };
            return decoupler;
        }

        private static ModuleDecouple Omni()
        {
            ModuleDecouple decoupler = Decoupler<ModuleDecouple>(null);
            decoupler.isOmniDecoupler = true;
            return decoupler;
        }

        private static ModuleDockingNode Port(Part onNode, bool stagingEnabled = true)
        {
            ModuleDockingNode port = new ModuleDockingNode();
            port.stagingEnabled = stagingEnabled;
            port.staged = true;
            port.referenceNode = new AttachNode { attachedPart = onNode };
            return port;
        }

        private static void AddTonneOfPropellant(Part part)
        {
            PartResourceDefinition definition =
                (PartResourceDefinition)FormatterServices.GetUninitializedObject(typeof(PartResourceDefinition));
            typeof(PartResourceDefinition).GetField("_density", Hidden).SetValue(definition, 0.005f);
            PartResource resource = (PartResource)FormatterServices.GetUninitializedObject(typeof(PartResource));
            resource.amount = 200;
            typeof(PartResource).GetFields(Hidden).Single(f => f.FieldType == typeof(PartResourceDefinition))
                .SetValue(resource, definition);
            part.Resources.dict.Add(1, resource);
        }

        private sealed class FakeShip
        {
            private readonly List<Part> parts = new List<Part>();

            public IReadOnlyList<Part> Parts => parts;

            public Part Add(Part parent, int stage, int separationIndex, params PartModule[] modules)
            {
                Part part = new Part();
                // Without a native pointer a Unity object equals null.
                typeof(UnityEngine.Object).GetField("m_CachedPtr", Hidden).SetValue(part, new IntPtr(1));
                PartModuleList list = (PartModuleList)FormatterServices.GetUninitializedObject(typeof(PartModuleList));
                typeof(PartModuleList).GetFields(Hidden).Single(f => f.FieldType == typeof(List<PartModule>))
                    .SetValue(list, modules.ToList());
                typeof(Part).GetField("modules", Hidden).SetValue(part, list);
                // GetResourceMass needs the list.
                typeof(Part).GetField("_resources", Hidden).SetValue(part, new PartResourceList(part));
                part.inverseStage = stage;
                part.separationIndex = separationIndex;
                part.stagingOn = true;
                part.parent = parent;
                parent?.children.Add(part);
                parts.Add(part);
                return part;
            }
        }
    }
}
