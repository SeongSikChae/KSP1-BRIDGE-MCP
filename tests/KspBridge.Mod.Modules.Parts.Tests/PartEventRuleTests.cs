using Microsoft.VisualStudio.TestTools.UnitTesting;

namespace KspBridge.Mod.Modules.Parts.Tests
{
    [TestClass]
    public sealed class PartEventRuleTests
    {
        private static readonly bool[] Both = { false, true };

        private static PartEventState Event(bool active = true, bool guiActive = true, bool disabledByVariant = false, bool advancedTweakable = false)
            => new PartEventState(active, guiActive, disabledByVariant, advancedTweakable);

        private static PartGameState Game(bool advancedTweakablesOn = true) => new PartGameState(advancedTweakablesOn);

        [TestMethod]
        public void PlainEvent_CanRun()
        {
            Assert.IsTrue(PartEventRule.CanRun(Event(), Game()));
        }

        [TestMethod]
        public void EventThatIsNotGuiActive_CannotRunWhateverTheSetting()
        {
            foreach (bool advancedTweakablesOn in Both)
                Assert.IsFalse(PartEventRule.CanRun(Event(guiActive: false), Game(advancedTweakablesOn)));
        }

        [TestMethod]
        public void EventThatIsNotActive_CannotRunWhateverTheSetting()
        {
            foreach (bool advancedTweakablesOn in Both)
                Assert.IsFalse(PartEventRule.CanRun(Event(active: false), Game(advancedTweakablesOn)));
        }

        [TestMethod]
        public void EventDisabledByVariant_CannotRunWhateverTheSetting()
        {
            foreach (bool advancedTweakablesOn in Both)
                Assert.IsFalse(PartEventRule.CanRun(Event(disabledByVariant: true), Game(advancedTweakablesOn)));
        }

        [TestMethod]
        public void AdvancedTweakableEvent_NeedsAdvancedTweakablesOn()
        {
            PartEventState evt = Event(advancedTweakable: true);
            Assert.IsFalse(PartEventRule.CanRun(evt, Game(advancedTweakablesOn: false)));
            Assert.IsTrue(PartEventRule.CanRun(evt, Game(advancedTweakablesOn: true)));
        }

        [TestMethod]
        public void EventThatIsNotAdvancedTweakable_CanRunWithTheSettingOff()
        {
            Assert.IsTrue(PartEventRule.CanRun(Event(advancedTweakable: false), Game(advancedTweakablesOn: false)));
        }

        [TestMethod]
        public void EveryInputCombination_MatchesTheRule()
        {
            int checkedCases = 0;
            foreach (bool active in Both)
            foreach (bool guiActive in Both)
            foreach (bool disabledByVariant in Both)
            foreach (bool advancedTweakable in Both)
            foreach (bool advancedTweakablesOn in Both)
            {
                bool expected = guiActive && active && !disabledByVariant && (!advancedTweakable || advancedTweakablesOn);
                bool actual = PartEventRule.CanRun(new PartEventState(active, guiActive, disabledByVariant, advancedTweakable), new PartGameState(advancedTweakablesOn));
                Assert.AreEqual(expected, actual,
                    $"active={active} guiActive={guiActive} variant={disabledByVariant} advanced={advancedTweakable} | tweakablesOn={advancedTweakablesOn}");
                checkedCases++;
            }
            Assert.AreEqual(32, checkedCases);
        }
    }
}
