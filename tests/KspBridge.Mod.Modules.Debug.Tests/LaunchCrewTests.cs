using Microsoft.VisualStudio.TestTools.UnitTesting;
using System.Linq;

namespace KspBridge.Mod.Modules.Debug.Tests
{
    [TestClass]
    public sealed class LaunchCrewTests
    {
        private static LaunchPart[] Parts(params (uint id, string name)[] parts) => parts.Select(p => new LaunchPart(p.id, p.name)).ToArray();

        private static string[] Describe(System.Collections.Generic.IEnumerable<LaunchPart> parts) => parts.Select(p => p.Id + ":" + p.Name).ToArray();

        [TestMethod]
        public void Split_MatchesPartsWithSameIdAndName()
        {
            LaunchSplit split = LaunchCrew.Split(
                Parts((100001, "mk1-3pod"), (100002, "crewCabin"), (100003, "fuelTank")),
                Parts((100003, "fuelTank"), (100001, "mk1-3pod"), (100002, "crewCabin")));

            CollectionAssert.AreEqual(new[] { "100003:fuelTank", "100001:mk1-3pod", "100002:crewCabin" }, Describe(split.Matched));
            Assert.AreEqual(0, split.Unmatched.Count);
        }

        [TestMethod]
        public void Split_KeepsCraftOrderInBothLists()
        {
            LaunchSplit split = LaunchCrew.Split(
                Parts((5, "a"), (2, "b")),
                Parts((9, "x"), (2, "b"), (7, "y"), (5, "a"), (1, "z")));

            CollectionAssert.AreEqual(new[] { "2:b", "5:a" }, Describe(split.Matched));
            CollectionAssert.AreEqual(new[] { "9:x", "7:y", "1:z" }, Describe(split.Unmatched));
        }

        [TestMethod]
        public void Split_SameIdDifferentNameAndMissingIdAreUnmatched()
        {
            LaunchSplit split = LaunchCrew.Split(
                Parts((100001, "fuelTank"), (100002, "mk1-3pod")),
                Parts((100001, "mk1-3pod"), (100002, "mk1-3pod"), (100003, "mk1-3pod")));

            CollectionAssert.AreEqual(new[] { "100002:mk1-3pod" }, Describe(split.Matched));
            CollectionAssert.AreEqual(new[] { "100001:mk1-3pod", "100003:mk1-3pod" }, Describe(split.Unmatched));
        }

        [TestMethod]
        public void Split_NameIsComparedExactly()
        {
            LaunchSplit split = LaunchCrew.Split(Parts((1, "mk1-3pod")), Parts((1, "Mk1-3pod"), (1, null)));

            Assert.AreEqual(0, split.Matched.Count);
            Assert.AreEqual(2, split.Unmatched.Count);
        }

        [TestMethod]
        public void Split_NoEditorPartsMakesEveryPartUnmatched()
        {
            LaunchSplit split = LaunchCrew.Split(Parts(), Parts((1, "a"), (2, "b")));

            Assert.AreEqual(0, split.Matched.Count);
            CollectionAssert.AreEqual(new[] { "1:a", "2:b" }, Describe(split.Unmatched));
        }

        [TestMethod]
        public void Split_EmptyCraftGivesEmptyLists()
        {
            LaunchSplit split = LaunchCrew.Split(Parts((1, "a")), Parts());

            Assert.AreEqual(0, split.Matched.Count);
            Assert.AreEqual(0, split.Unmatched.Count);
        }
    }
}
