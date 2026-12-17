using Microsoft.VisualStudio.TestTools.UnitTesting;

namespace KspBridge.Mod.Modules.Parts.Tests
{
    [TestClass]
    public sealed class VesselSplitRuleTests
    {
        [TestMethod]
        public void DecouplerBase_Decouple_Splits()
        {
            Assert.IsTrue(VesselSplitRule.Splits(EventModuleKind.DecouplerBase, "Decouple", partHasStageSeparator: true));
        }

        [TestMethod]
        public void DockingNode_UndockAndDecouple_Split()
        {
            Assert.IsTrue(VesselSplitRule.Splits(EventModuleKind.DockingNode, "Undock", partHasStageSeparator: true));
            Assert.IsTrue(VesselSplitRule.Splits(EventModuleKind.DockingNode, "Decouple", partHasStageSeparator: true));
        }

        [TestMethod]
        public void GrappleNode_ReleaseAndDecouple_Split()
        {
            Assert.IsTrue(VesselSplitRule.Splits(EventModuleKind.GrappleNode, "Release", partHasStageSeparator: false));
            Assert.IsTrue(VesselSplitRule.Splits(EventModuleKind.GrappleNode, "Decouple", partHasStageSeparator: false));
        }

        [TestMethod]
        public void LaunchClamp_Release_Splits()
        {
            Assert.IsTrue(VesselSplitRule.Splits(EventModuleKind.LaunchClamp, "Release", partHasStageSeparator: true));
        }

        [TestMethod]
        public void EvaKerbal_OnDeboardSeat_Splits()
        {
            Assert.IsTrue(VesselSplitRule.Splits(EventModuleKind.EvaKerbal, "OnDeboardSeat", partHasStageSeparator: false));
        }

        [TestMethod]
        public void TestSubject_RunTestEvent_SplitsOnlyWhenThePartHasAStageSeparator()
        {
            Assert.IsTrue(VesselSplitRule.Splits(EventModuleKind.TestSubject, "RunTestEvent", partHasStageSeparator: true));
            Assert.IsFalse(VesselSplitRule.Splits(EventModuleKind.TestSubject, "RunTestEvent", partHasStageSeparator: false));
        }

        [TestMethod]
        public void SameVesselEvents_DoNotSplit()
        {
            Assert.IsFalse(VesselSplitRule.Splits(EventModuleKind.DockingNode, "UndockSameVessel", partHasStageSeparator: true));
            Assert.IsFalse(VesselSplitRule.Splits(EventModuleKind.GrappleNode, "ReleaseSameVessel", partHasStageSeparator: false));
        }

        [TestMethod]
        public void DeployEvents_DoNotSplit()
        {
            Assert.IsFalse(VesselSplitRule.Splits(EventModuleKind.Other, "Extend", partHasStageSeparator: false));
            Assert.IsFalse(VesselSplitRule.Splits(EventModuleKind.Other, "Retract", partHasStageSeparator: true));
        }

        [TestMethod]
        public void ModuleKindNotInTheList_NeverSplits()
        {
            foreach (string name in new[] { "Decouple", "Undock", "Release", "OnDeboardSeat", "RunTestEvent" })
                Assert.IsFalse(VesselSplitRule.Splits(EventModuleKind.Other, name, partHasStageSeparator: true), name);
        }

        [TestMethod]
        public void EventNameWithOtherCase_DoesNotSplit()
        {
            Assert.IsFalse(VesselSplitRule.Splits(EventModuleKind.DecouplerBase, "decouple", partHasStageSeparator: true));
            Assert.IsFalse(VesselSplitRule.Splits(EventModuleKind.DockingNode, "UNDOCK", partHasStageSeparator: true));
        }

        [TestMethod]
        public void MismatchedKindAndEventName_DoesNotSplit()
        {
            Assert.IsFalse(VesselSplitRule.Splits(EventModuleKind.LaunchClamp, "Undock", partHasStageSeparator: true));
            Assert.IsFalse(VesselSplitRule.Splits(EventModuleKind.DecouplerBase, "Undock", partHasStageSeparator: true));
            Assert.IsFalse(VesselSplitRule.Splits(EventModuleKind.EvaKerbal, "Release", partHasStageSeparator: true));
            Assert.IsFalse(VesselSplitRule.Splits(EventModuleKind.TestSubject, "Decouple", partHasStageSeparator: true));
        }

        [TestMethod]
        public void SplittingEventOnRails_IsRefusedWithAReasonThatSaysOnRails()
        {
            string reason = VesselSplitRule.RailsRejection(activeVesselOnRails: true, eventSplitsVessel: true);
            Assert.IsNotNull(reason);
            StringAssert.Contains(reason, "on rails");
        }

        [TestMethod]
        public void SplittingEventOffRails_IsNotRefused()
        {
            Assert.IsNull(VesselSplitRule.RailsRejection(activeVesselOnRails: false, eventSplitsVessel: true));
        }

        [TestMethod]
        public void NonSplittingEventOnRails_IsNotRefused()
        {
            Assert.IsNull(VesselSplitRule.RailsRejection(activeVesselOnRails: true, eventSplitsVessel: false));
        }
    }
}
