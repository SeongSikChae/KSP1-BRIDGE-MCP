using Microsoft.VisualStudio.TestTools.UnitTesting;
using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Modules.Parts.Tests
{
    [TestClass]
    public sealed class ParachuteScanTests
    {
        private static ParachuteFact Chute(int moduleIndex) => new ParachuteFact(moduleIndex, "STOWED", "SAFE");

        private static int[] Numbers(List<ParachuteFact> facts) => facts.Select(f => f.ModuleIndex).ToArray();

        [TestMethod]
        public void OnlyTheNumbersThatGiveAFact_AreKept_InAscendingOrder()
        {
            List<ParachuteFact> facts = ParachuteScan.Collect(6, i => i == 1 || i == 4 ? Chute(i) : (ParachuteFact?)null);
            CollectionAssert.AreEqual(new[] { 1, 4 }, Numbers(facts));
        }

        [TestMethod]
        public void ModuleNumberZeroAlone_GivesZero()
        {
            List<ParachuteFact> facts = ParachuteScan.Collect(3, i => i == 0 ? Chute(i) : (ParachuteFact?)null);
            CollectionAssert.AreEqual(new[] { 0 }, Numbers(facts));
        }

        [TestMethod]
        public void NoFact_GivesAnEmptyList()
        {
            Assert.AreEqual(0, ParachuteScan.Collect(4, i => null).Count);
        }

        [TestMethod]
        public void NoModules_NeverAsksForAFact()
        {
            int calls = 0;
            List<ParachuteFact> facts = ParachuteScan.Collect(0, i =>
            {
                calls++;
                return Chute(i);
            });
            Assert.AreEqual(0, calls);
            Assert.AreEqual(0, facts.Count);
        }

        [TestMethod]
        public void TwoParachutesAtTwoAndFive_AreKeptUnderTwoAndFiveNotZeroAndOne()
        {
            List<ParachuteFact> facts = ParachuteScan.Collect(7, i => i == 2 || i == 5 ? Chute(i) : (ParachuteFact?)null);
            CollectionAssert.AreEqual(new[] { 2, 5 }, Numbers(facts));
        }
    }
}
