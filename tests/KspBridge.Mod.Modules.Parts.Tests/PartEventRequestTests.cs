using KspBridge.Mod.Core;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Parts.Tests
{
    [TestClass]
    public sealed class PartEventRequestTests
    {
        private static Dictionary<string, object> Args(object id, object moduleIndex, object eventName)
        {
            Dictionary<string, object> args = new Dictionary<string, object>();
            if (id != null)
                args["id"] = id;
            if (moduleIndex != null)
                args["module_index"] = moduleIndex;
            if (eventName != null)
                args["event"] = eventName;
            return args;
        }

        private static PartEventRequest Request(int moduleIndex, string eventName)
            => PartEventRequest.Read(Args(7.0, (double)moduleIndex, eventName));

        private static ModuleEventsFact Module(string name, bool enabled, params ModuleEventFact[] events)
            => new ModuleEventsFact(name, enabled, events);

        private static ModuleEventFact Event(string name, bool canRun) => new ModuleEventFact(name, canRun);

        private static BridgeException AssertBadRequest(System.Action action)
        {
            BridgeException ex = Assert.ThrowsExactly<BridgeException>(action);
            Assert.AreEqual("bad_request", ex.Code);
            return ex;
        }

        [TestMethod]
        public void Read_TakesIdModuleIndexAndEvent()
        {
            PartEventRequest request = PartEventRequest.Read(Args(1234.0, 2.0, "Extend"));
            Assert.AreEqual(1234u, request.PartId);
            Assert.AreEqual(2, request.ModuleIndex);
            Assert.AreEqual("Extend", request.EventName);
        }

        [TestMethod]
        public void Read_AcceptsTheLargestPartIdAndZeroValues()
        {
            Assert.AreEqual(4294967295u, PartEventRequest.Read(Args(4294967295.0, 0.0, "Extend")).PartId);
            PartEventRequest zero = PartEventRequest.Read(Args(0.0, 0.0, "Extend"));
            Assert.AreEqual(0u, zero.PartId);
            Assert.AreEqual(0, zero.ModuleIndex);
        }

        [TestMethod]
        public void Read_MissingField_IsBadRequestNamingTheField()
        {
            StringAssert.Contains(AssertBadRequest(() => PartEventRequest.Read(Args(null, 0.0, "Extend"))).Message, "id");
            StringAssert.Contains(AssertBadRequest(() => PartEventRequest.Read(Args(7.0, null, "Extend"))).Message, "module_index");
            StringAssert.Contains(AssertBadRequest(() => PartEventRequest.Read(Args(7.0, 0.0, null))).Message, "event");
        }

        [TestMethod]
        public void Read_BadId_IsBadRequest()
        {
            foreach (object id in new object[] { "7", -1.0, 1.5, 4294967296.0, double.NaN, double.PositiveInfinity, true, new List<object>() })
                AssertBadRequest(() => PartEventRequest.Read(Args(id, 0.0, "Extend")));
        }

        [TestMethod]
        public void Read_BadId_NamesTheValue()
        {
            StringAssert.Contains(AssertBadRequest(() => PartEventRequest.Read(Args(1.5, 0.0, "Extend"))).Message, "1.5");
            StringAssert.Contains(AssertBadRequest(() => PartEventRequest.Read(Args(-1.0, 0.0, "Extend"))).Message, "-1");
        }

        [TestMethod]
        public void Read_BadModuleIndex_IsBadRequest()
        {
            foreach (object moduleIndex in new object[] { "0", -1.0, 1.5, 2147483648.0, double.NaN, false })
                AssertBadRequest(() => PartEventRequest.Read(Args(7.0, moduleIndex, "Extend")));
        }

        [TestMethod]
        public void Read_EventThatIsNotAString_IsBadRequest()
        {
            foreach (object eventName in new object[] { 3.0, true, new List<object>(), new Dictionary<string, object>() })
                AssertBadRequest(() => PartEventRequest.Read(Args(7.0, 0.0, eventName)));
        }

        [TestMethod]
        public void Choose_ModuleNumberPastTheLastModule_IsNoSuchModule()
        {
            PartEventChoice choice = Request(2, "Extend").Choose(new[] { Module("A", true, Event("Extend", true)), Module("B", true) });
            Assert.AreEqual(PartEventRejection.NoSuchModule, choice.Rejection);
            Assert.IsFalse(string.IsNullOrEmpty(choice.Reason));
        }

        [TestMethod]
        public void Choose_PartWithoutModules_IsNoSuchModule()
        {
            PartEventChoice choice = Request(0, "Extend").Choose(new ModuleEventsFact[0]);
            Assert.AreEqual(PartEventRejection.NoSuchModule, choice.Rejection);
        }

        [TestMethod]
        public void Choose_NameThatTheModuleDoesNotHave_IsNoSuchEvent()
        {
            PartEventChoice choice = Request(0, "NoSuchEvent").Choose(new[] { Module("ModuleDeployableSolarPanel", true, Event("Extend", true)) });
            Assert.AreEqual(PartEventRejection.NoSuchEvent, choice.Rejection);
            StringAssert.Contains(choice.Reason, "NoSuchEvent");
        }

        [TestMethod]
        public void Choose_NameIsOnlyFoundInAnotherModule_IsNoSuchEvent()
        {
            PartEventChoice choice = Request(1, "Extend").Choose(new[] { Module("A", true, Event("Extend", true)), Module("B", true, Event("Retract", true)) });
            Assert.AreEqual(PartEventRejection.NoSuchEvent, choice.Rejection);
        }

        [TestMethod]
        public void Choose_NameIsCaseSensitive()
        {
            PartEventChoice choice = Request(0, "extend").Choose(new[] { Module("A", true, Event("Extend", true)) });
            Assert.AreEqual(PartEventRejection.NoSuchEvent, choice.Rejection);
        }

        [TestMethod]
        public void Choose_EventThatCannotBeRunNow_IsNotRunnable()
        {
            PartEventChoice choice = Request(0, "Retract").Choose(new[] { Module("A", true, Event("Extend", true), Event("Retract", false)) });
            Assert.AreEqual(PartEventRejection.NotRunnable, choice.Rejection);
            StringAssert.Contains(choice.Reason, "Retract");
        }

        [TestMethod]
        public void Choose_EventOfASwitchedOffModule_IsNotRunnableEvenWhenTheRuleSaysYes()
        {
            PartEventChoice choice = Request(0, "Extend").Choose(new[] { Module("A", false, Event("Extend", true)) });
            Assert.AreEqual(PartEventRejection.NotRunnable, choice.Rejection);
        }

        [TestMethod]
        public void Choose_EventThatCanBeRun_GivesItsPositionInTheModule()
        {
            PartEventChoice choice = Request(1, "Undock").Choose(new[]
            {
                Module("A", true, Event("Undock", true)),
                Module("B", true, Event("Other", true), Event("Undock", true), Event("Another", true)),
            });
            Assert.IsNull(choice.Rejection);
            Assert.AreEqual(1, choice.EventPosition);
            Assert.IsNull(choice.Reason);
        }

        [TestMethod]
        public void Choose_TwoEventsWithTheNameAndOnlyTheSecondCanBeRun_GivesTheSecond()
        {
            PartEventChoice choice = Request(0, "Extend").Choose(new[] { Module("A", true, Event("Extend", false), Event("Extend", true)) });
            Assert.IsNull(choice.Rejection);
            Assert.AreEqual(1, choice.EventPosition);
        }

        [TestMethod]
        public void Choose_TwoEventsWithTheNameAndBothCanBeRun_GivesTheFirst()
        {
            PartEventChoice choice = Request(0, "Extend").Choose(new[] { Module("A", true, Event("Extend", true), Event("Extend", true)) });
            Assert.AreEqual(0, choice.EventPosition);
        }

        [TestMethod]
        public void Choose_TwoEventsWithTheNameAndNoneCanBeRun_IsNotRunnable()
        {
            PartEventChoice choice = Request(0, "Extend").Choose(new[] { Module("A", true, Event("Extend", false), Event("Extend", false)) });
            Assert.AreEqual(PartEventRejection.NotRunnable, choice.Rejection);
        }
    }
}
