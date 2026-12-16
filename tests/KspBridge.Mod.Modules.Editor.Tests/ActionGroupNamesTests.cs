using KspBridge.Mod.Core;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Modules.Editor.Tests
{
    [TestClass]
    public sealed class ActionGroupNamesTests
    {
        [TestMethod]
        public void ToNames_None_IsEmpty()
        {
            Assert.AreEqual(0, ActionGroupNames.ToNames(KSPActionGroup.None).Count);
        }

        [TestMethod]
        public void ToNames_Stage_IsStage()
        {
            CollectionAssert.AreEqual(new[] { "stage" }, ActionGroupNames.ToNames(KSPActionGroup.Stage));
        }

        [TestMethod]
        public void ToNames_RcsAndSas_FollowGameBitOrder()
        {
            CollectionAssert.AreEqual(new[] { "rcs", "sas" }, ActionGroupNames.ToNames(KSPActionGroup.SAS | KSPActionGroup.RCS));
        }

        [TestMethod]
        public void ToNames_AbortAndCustom03_CustomComesAfterAbort()
        {
            CollectionAssert.AreEqual(new[] { "abort", "3" }, ActionGroupNames.ToNames(KSPActionGroup.Custom03 | KSPActionGroup.Abort));
        }

        [TestMethod]
        public void ToNames_ManyGroups_FollowGameBitOrder()
        {
            KSPActionGroup groups = KSPActionGroup.Custom10 | KSPActionGroup.Custom01 | KSPActionGroup.Abort
                                    | KSPActionGroup.Brakes | KSPActionGroup.Light | KSPActionGroup.Gear;
            CollectionAssert.AreEqual(new[] { "gear", "light", "brakes", "abort", "1", "10" }, ActionGroupNames.ToNames(groups));
        }

        [TestMethod]
        public void ToNames_ReplaceWithDefault_SkipsBitsWithoutName()
        {
            CollectionAssert.AreEqual(ActionGroupNames.AllNames.ToList(), ActionGroupNames.ToNames(KSPActionGroup.REPLACEWITHDEFAULT));
            CollectionAssert.AreEqual(new[] { "stage" }, ActionGroupNames.ToNames((KSPActionGroup)(1 | 0x20000)));
        }

        [TestMethod]
        public void AssignableNames_AreThe14GroupsOfAssignment()
        {
            string[] expected = { "1", "2", "3", "4", "5", "6", "7", "8", "9", "10", "gear", "light", "brakes", "abort" };
            CollectionAssert.AreEquivalent(expected, ActionGroupNames.AssignableNames.ToList());
        }

        [TestMethod]
        public void Parse_EachAssignableName_IsOneDistinctBit()
        {
            KSPActionGroup all = KSPActionGroup.None;
            foreach (string name in ActionGroupNames.AssignableNames)
            {
                KSPActionGroup group = ActionGroupNames.Parse(new List<object> { name }, "add");
                Assert.AreNotEqual(KSPActionGroup.None, group, name);
                Assert.AreEqual(KSPActionGroup.None, all & group, name);
                CollectionAssert.AreEqual(new[] { name }, ActionGroupNames.ToNames(group), name);
                all |= group;
            }
            Assert.AreEqual(14, ActionGroupNames.ToNames(all).Count);
        }

        [TestMethod]
        public void Parse_SameNameRepeated_IsSameAsOnce()
        {
            Assert.AreEqual(
                ActionGroupNames.Parse(new List<object> { "light" }, "add"),
                ActionGroupNames.Parse(new List<object> { "light", "light", "light" }, "add"));
        }

        [TestMethod]
        public void Parse_NullList_IsNone()
        {
            Assert.AreEqual(KSPActionGroup.None, ActionGroupNames.Parse(null, "add"));
        }

        [TestMethod]
        public void Parse_EmptyList_IsNone()
        {
            Assert.AreEqual(KSPActionGroup.None, ActionGroupNames.Parse(new List<object>(), "remove"));
        }

        [TestMethod]
        [DataRow("stage")]
        [DataRow("sas")]
        [DataRow("rcs")]
        [DataRow("Light")]
        [DataRow("Custom01")]
        [DataRow("0")]
        [DataRow("11")]
        [DataRow("")]
        [DataRow("none")]
        public void Parse_NameNotAssignable_IsBadRequestNamingIt(string name)
        {
            BridgeException error = Assert.ThrowsExactly<BridgeException>(() => ActionGroupNames.Parse(new List<object> { "gear", name }, "add"));
            Assert.AreEqual("bad_request", error.Code);
            StringAssert.Contains(error.Message, "'" + name + "'");
            StringAssert.Contains(error.Message, "'add'");
        }

        [TestMethod]
        public void Parse_NullElement_IsBadRequest()
        {
            BridgeException error = Assert.ThrowsExactly<BridgeException>(() => ActionGroupNames.Parse(new List<object> { null }, "remove"));
            Assert.AreEqual("bad_request", error.Code);
            StringAssert.Contains(error.Message, "'remove'");
        }

        [TestMethod]
        public void Parse_NumberElement_IsBadRequest()
        {
            BridgeException error = Assert.ThrowsExactly<BridgeException>(() => ActionGroupNames.Parse(new List<object> { 3.0 }, "add"));
            Assert.AreEqual("bad_request", error.Code);
        }

        [TestMethod]
        public void Check_BothNone_IsBadRequest()
        {
            BridgeException error = Assert.ThrowsExactly<BridgeException>(() => ActionGroupNames.Check(KSPActionGroup.None, KSPActionGroup.None));
            Assert.AreEqual("bad_request", error.Code);
        }

        [TestMethod]
        public void Check_OneSideOnly_Passes()
        {
            ActionGroupNames.Check(KSPActionGroup.Custom03, KSPActionGroup.None);
            ActionGroupNames.Check(KSPActionGroup.None, KSPActionGroup.Gear);
        }

        [TestMethod]
        public void Check_Overlap_IsBadRequestNamingTheGroup()
        {
            BridgeException error = Assert.ThrowsExactly<BridgeException>(() => ActionGroupNames.Check(
                KSPActionGroup.Custom01 | KSPActionGroup.Custom02, KSPActionGroup.Custom02));
            Assert.AreEqual("bad_request", error.Code);
            StringAssert.Contains(error.Message, "2");
        }

        [TestMethod]
        public void LockedNames_DefaultOpenCustomClosed_ListsCustomRequested()
        {
            KSPActionGroup requested = KSPActionGroup.Custom01 | KSPActionGroup.Gear;
            CollectionAssert.AreEqual(new[] { "1" }, ActionGroupNames.LockedNames(requested, stockUnlocked: true, customUnlocked: false));
        }

        [TestMethod]
        public void LockedNames_BothClosed_ListsEveryRequested()
        {
            KSPActionGroup requested = KSPActionGroup.Custom01 | KSPActionGroup.Gear;
            CollectionAssert.AreEqual(new[] { "gear", "1" }, ActionGroupNames.LockedNames(requested, stockUnlocked: false, customUnlocked: false));
        }

        [TestMethod]
        public void LockedNames_BothOpen_IsEmpty()
        {
            KSPActionGroup requested = ActionGroupNames.Parse(ActionGroupNames.AssignableNames.Cast<object>().ToList(), "add");
            Assert.AreEqual(0, ActionGroupNames.LockedNames(requested, stockUnlocked: true, customUnlocked: true).Count);
        }

        [TestMethod]
        public void LockedNames_BothClosed_AllFourteenAreLocked()
        {
            KSPActionGroup requested = ActionGroupNames.Parse(ActionGroupNames.AssignableNames.Cast<object>().ToList(), "add");
            Assert.AreEqual(14, ActionGroupNames.LockedNames(requested, stockUnlocked: false, customUnlocked: false).Count);
        }

        [TestMethod]
        public void LockedNames_NothingRequested_IsEmpty()
        {
            Assert.AreEqual(0, ActionGroupNames.LockedNames(KSPActionGroup.None, stockUnlocked: false, customUnlocked: false).Count);
        }

        [TestMethod]
        public void Apply_AddGroupAlreadyIn_IsSameValue()
        {
            KSPActionGroup current = KSPActionGroup.Custom03 | KSPActionGroup.Light;
            Assert.AreEqual(current, ActionGroupNames.Apply(current, KSPActionGroup.Light, KSPActionGroup.None));
        }

        [TestMethod]
        public void Apply_RemoveGroupNotIn_IsSameValue()
        {
            KSPActionGroup current = KSPActionGroup.Custom03 | KSPActionGroup.Light;
            Assert.AreEqual(current, ActionGroupNames.Apply(current, KSPActionGroup.None, KSPActionGroup.Abort));
        }

        [TestMethod]
        public void Apply_AddAndRemoveInOneRequest_SwapsGroups()
        {
            Assert.AreEqual(KSPActionGroup.Gear, ActionGroupNames.Apply(KSPActionGroup.Light, KSPActionGroup.Gear, KSPActionGroup.Light));
        }

        [TestMethod]
        public void Apply_KeepsStageAndSasBits()
        {
            KSPActionGroup current = KSPActionGroup.Stage | KSPActionGroup.SAS | KSPActionGroup.Light;
            KSPActionGroup result = ActionGroupNames.Apply(current, KSPActionGroup.Custom01, KSPActionGroup.Light);
            Assert.AreEqual(KSPActionGroup.Stage | KSPActionGroup.SAS | KSPActionGroup.Custom01, result);
        }

        [TestMethod]
        public void AllNames_HaveNoDuplicatesAndContainEveryAssignableName()
        {
            List<string> all = ActionGroupNames.AllNames.ToList();
            Assert.AreEqual(all.Count, all.Distinct().Count());
            Assert.AreEqual(17, all.Count);
            foreach (string name in ActionGroupNames.AssignableNames)
                Assert.IsTrue(all.Contains(name), name);
            CollectionAssert.IsSubsetOf(new[] { "stage", "sas", "rcs" }, all);
        }
    }
}
