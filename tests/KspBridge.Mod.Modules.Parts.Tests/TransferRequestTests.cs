using KspBridge.Mod.Core;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Parts.Tests
{
    [TestClass]
    public sealed class TransferRequestTests
    {
        private static Dictionary<string, object> Args(object fromId, object toId, object resource, object amount = null)
        {
            Dictionary<string, object> args = new Dictionary<string, object>();
            if (fromId != null)
                args["from_id"] = fromId;
            if (toId != null)
                args["to_id"] = toId;
            if (resource != null)
                args["resource"] = resource;
            if (amount != null)
                args["amount"] = amount;
            return args;
        }

        private static BridgeException AssertBadRequest(System.Action action)
        {
            BridgeException ex = Assert.ThrowsExactly<BridgeException>(action);
            Assert.AreEqual("bad_request", ex.Code);
            return ex;
        }

        [TestMethod]
        public void Read_TakesBothIdsTheResourceAndTheAmount()
        {
            TransferRequest request = TransferRequest.Read(Args(1234.0, 5678.0, "LiquidFuel", 12.5));
            Assert.AreEqual(1234u, request.FromId);
            Assert.AreEqual(5678u, request.ToId);
            Assert.AreEqual("LiquidFuel", request.Resource);
            Assert.AreEqual(12.5, request.Amount);
        }

        [TestMethod]
        public void Read_AmountLeftOut_IsNoAmount()
        {
            Assert.IsNull(TransferRequest.Read(Args(1.0, 2.0, "LiquidFuel")).Amount);
        }

        [TestMethod]
        public void Read_AmountNull_IsNoAmount()
        {
            Dictionary<string, object> args = Args(1.0, 2.0, "LiquidFuel");
            args["amount"] = null;
            Assert.IsNull(TransferRequest.Read(args).Amount);
        }

        [TestMethod]
        public void Read_AcceptsTheLargestAndSmallestPartIds()
        {
            TransferRequest request = TransferRequest.Read(Args(4294967295.0, 0.0, "LiquidFuel"));
            Assert.AreEqual(4294967295u, request.FromId);
            Assert.AreEqual(0u, request.ToId);
        }

        [TestMethod]
        public void Read_MissingRequiredField_IsBadRequestNamingTheField()
        {
            StringAssert.Contains(AssertBadRequest(() => TransferRequest.Read(Args(null, 2.0, "LiquidFuel"))).Message, "from_id");
            StringAssert.Contains(AssertBadRequest(() => TransferRequest.Read(Args(1.0, null, "LiquidFuel"))).Message, "to_id");
            StringAssert.Contains(AssertBadRequest(() => TransferRequest.Read(Args(1.0, 2.0, null))).Message, "resource");
        }

        [TestMethod]
        public void Read_BadFromId_IsBadRequestNamingTheField()
        {
            foreach (object id in new object[] { "1", -1.0, 1.5, 4294967296.0, double.NaN, double.PositiveInfinity, true, new List<object>() })
                StringAssert.Contains(AssertBadRequest(() => TransferRequest.Read(Args(id, 2.0, "LiquidFuel"))).Message, "from_id");
        }

        [TestMethod]
        public void Read_BadToId_IsBadRequestNamingTheField()
        {
            foreach (object id in new object[] { "2", -1.0, 1.5, 4294967296.0, double.NaN, false })
                StringAssert.Contains(AssertBadRequest(() => TransferRequest.Read(Args(1.0, id, "LiquidFuel"))).Message, "to_id");
        }

        [TestMethod]
        public void Read_BadId_NamesTheValue()
        {
            StringAssert.Contains(AssertBadRequest(() => TransferRequest.Read(Args(1.5, 2.0, "LiquidFuel"))).Message, "1.5");
            StringAssert.Contains(AssertBadRequest(() => TransferRequest.Read(Args(1.0, -7.0, "LiquidFuel"))).Message, "-7");
        }

        [TestMethod]
        public void Read_ResourceThatIsNotAString_IsBadRequest()
        {
            foreach (object resource in new object[] { 3.0, true, new List<object>(), new Dictionary<string, object>() })
                StringAssert.Contains(AssertBadRequest(() => TransferRequest.Read(Args(1.0, 2.0, resource))).Message, "resource");
        }

        [TestMethod]
        public void Read_AmountZeroOrNegative_IsBadRequestNamingTheField()
        {
            foreach (object amount in new object[] { 0.0, -5.0, -0.001, double.NaN, double.NegativeInfinity })
                StringAssert.Contains(AssertBadRequest(() => TransferRequest.Read(Args(1.0, 2.0, "LiquidFuel", amount))).Message, "amount");
        }

        [TestMethod]
        public void Read_AmountThatIsNotANumber_IsBadRequestNamingTheField()
        {
            foreach (object amount in new object[] { "10", true, new List<object>() })
                StringAssert.Contains(AssertBadRequest(() => TransferRequest.Read(Args(1.0, 2.0, "LiquidFuel", amount))).Message, "amount");
        }

        [TestMethod]
        public void Read_VerySmallPositiveAmount_IsAccepted()
        {
            Assert.AreEqual(1e-9, TransferRequest.Read(Args(1.0, 2.0, "LiquidFuel", 1e-9)).Amount);
        }
    }
}
