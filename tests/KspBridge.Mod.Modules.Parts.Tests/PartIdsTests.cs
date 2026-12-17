using KspBridge.Mod.Core;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Modules.Parts.Tests
{
    [TestClass]
    public sealed class PartIdsTests
    {
        private static readonly uint[] Vessel = { 9, 3, 5, 100, 4294967295 };

        private static List<object> Ids(params object[] values) => new List<object>(values);

        [TestMethod]
        public void Omitted_MeansEveryPartInVesselOrder()
        {
            CollectionAssert.AreEqual(Vessel, PartIds.Resolve(null, Vessel).ToArray());
        }

        [TestMethod]
        public void EmptyList_MeansEveryPartInVesselOrder()
        {
            CollectionAssert.AreEqual(Vessel, PartIds.Resolve(Ids(), Vessel).ToArray());
        }

        [TestMethod]
        public void RepeatedId_CountsOnce()
        {
            CollectionAssert.AreEqual(new uint[] { 3, 5 }, PartIds.Resolve(Ids(3.0, 3.0, 5.0), Vessel).ToArray());
        }

        [TestMethod]
        public void SelectedParts_KeepTheVesselOrderNotTheRequestOrder()
        {
            CollectionAssert.AreEqual(new uint[] { 9, 5 }, PartIds.Resolve(Ids(5.0, 9.0), Vessel).ToArray());
        }

        [TestMethod]
        public void SinglePart_IsOnlyThatPart()
        {
            CollectionAssert.AreEqual(new uint[] { 100 }, PartIds.Resolve(Ids(100.0), Vessel).ToArray());
        }

        [TestMethod]
        public void LargestUintId_IsAccepted()
        {
            CollectionAssert.AreEqual(new uint[] { 4294967295 }, PartIds.Resolve(Ids(4294967295.0), Vessel).ToArray());
        }

        [TestMethod]
        public void NotAnArray_IsBadRequest()
        {
            foreach (object raw in new object[] { 3.0, "3", true, new Dictionary<string, object>() })
                AssertBadRequest(() => PartIds.Resolve(raw, Vessel));
        }

        [TestMethod]
        public void BadElement_IsBadRequest()
        {
            foreach (object element in new object[] { -1.0, 1.5, 4294967296.0, double.NaN, "a", "3", true, null, new List<object>() })
                AssertBadRequest(() => PartIds.Resolve(Ids(3.0, element), Vessel));
        }

        [TestMethod]
        public void BadElement_NamesTheValue()
        {
            BridgeException ex = AssertBadRequest(() => PartIds.Resolve(Ids("a"), Vessel));
            StringAssert.Contains(ex.Message, "a");
            ex = AssertBadRequest(() => PartIds.Resolve(Ids(1.5), Vessel));
            StringAssert.Contains(ex.Message, "1.5");
        }

        [TestMethod]
        public void UnknownId_IsBadRequestNamingTheId()
        {
            BridgeException ex = AssertBadRequest(() => PartIds.Resolve(Ids(77.0), Vessel));
            StringAssert.Contains(ex.Message, "77");
        }

        [TestMethod]
        public void OneUnknownIdAmongKnownOnes_RejectsTheWholeRequest()
        {
            BridgeException ex = AssertBadRequest(() => PartIds.Resolve(Ids(3.0, 77.0, 78.0, 5.0), Vessel));
            StringAssert.Contains(ex.Message, "77");
            StringAssert.Contains(ex.Message, "78");
        }

        private static BridgeException AssertBadRequest(System.Action action)
        {
            BridgeException ex = Assert.ThrowsExactly<BridgeException>(action);
            Assert.AreEqual("bad_request", ex.Code);
            return ex;
        }
    }
}
