using KspBridge.Mod.Core;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System;
using System.Collections.Generic;
using System.Linq;
using System.Reflection;
using System.Runtime.Serialization;

namespace KspBridge.Mod.Modules.Control.Tests
{
    [TestClass]
    public sealed class PhysicsStepTests
    {
        private const BindingFlags Hidden = BindingFlags.Instance | BindingFlags.Public | BindingFlags.NonPublic;

        private readonly EventLog events = new EventLog(() => 0);

        [TestMethod]
        public void ThrottleAndStage_NeedPhysics()
        {
            IStepRun throttle = new ThrottleStepType(events).Create(new Dictionary<string, object> { ["value"] = 1.0 });
            IStepRun stage = new StageStepType(events).Create(new Dictionary<string, object>());

            foreach (IStepRun run in new[] { throttle, stage })
            {
                Assert.IsInstanceOfType<IPhysicsStep>(run);
                Assert.IsTrue(((IPhysicsStep)run).NeedsPhysics(new Vessel()));
            }
        }

        [TestMethod]
        [DataRow(typeof(ModuleDecouple), "DecoupleAction", true)]
        [DataRow(typeof(ModuleAnchoredDecoupler), "DecoupleAction", true)]
        [DataRow(typeof(ModuleDockingNode), "UndockAction", true)]
        [DataRow(typeof(ModuleDockingNode), "DecoupleAction", true)]
        [DataRow(typeof(ModuleGrappleNode), "ReleaseAction", true)]
        [DataRow(typeof(ModuleGrappleNode), "DecoupleAction", true)]
        [DataRow(typeof(LaunchClamp), "ReleaseClamp", true)]
        [DataRow(typeof(KerbalSeat), "LeaveSeat", true)]
        [DataRow(typeof(KerbalSeat), "MakeReferenceToggle", false)]
        [DataRow(typeof(ModuleDockingNode), "EnableXFeedAction", false)]
        public void ActionGroup_NeedsPhysicsOnlyWhenItsGroupHasASplittingAction(Type module, string action, bool expected)
        {
            Assert.IsNotNull(module.GetMethod(action)?.GetCustomAttribute<KSPAction>(), "not a part action");
            Vessel vessel = VesselWithBoundAction(module, action);

            foreach (string state in new[] { "on", "off", "toggle" })
            {
                Assert.AreEqual(expected, GroupRun("1", state).NeedsPhysics(vessel), state);
                Assert.IsFalse(GroupRun("2", state).NeedsPhysics(vessel), state);
            }
        }

        private IPhysicsStep GroupRun(string group, string state)
            => (IPhysicsStep)new ActionGroupStepType(events).Create(
                new Dictionary<string, object> { ["group"] = group, ["state"] = state });

        /// <summary>
        /// A vessel of one part whose module has the action on group 1. Without Unity, new objects have no actions, so the game's
        /// private lists are filled here.
        /// </summary>
        private static Vessel VesselWithBoundAction(Type moduleType, string actionName)
        {
            PartModule module = (PartModule)Activator.CreateInstance(moduleType);
            Part part = new Part();
            typeof(Part).GetField("actions", Hidden).SetValue(part, new BaseActionList(part, null));
            PartModuleList modules = (PartModuleList)FormatterServices.GetUninitializedObject(typeof(PartModuleList));
            typeof(PartModuleList).GetFields(Hidden).Single(f => f.FieldType == typeof(List<PartModule>))
                .SetValue(modules, new List<PartModule> { module });
            typeof(Part).GetField("modules", Hidden).SetValue(part, modules);
            BaseActionList actions = new BaseActionList(part, module);
            actions.Clear();
            actions.module = module;
            BaseAction bound = new BaseAction(actions, actionName, _ => { }, new KSPAction("test"));
            bound.actionGroup = KSPActionGroup.Custom01;
            actions.Add(bound);
            typeof(PartModule).GetField("actions", Hidden).SetValue(module, actions);
            module.isEnabled = true;
            return new Vessel { parts = new List<Part> { part } };
        }
    }
}
