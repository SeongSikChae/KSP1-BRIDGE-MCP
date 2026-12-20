using KspBridge.Mod.Core;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Warp.Tests
{
    [TestClass]
    public sealed class FreeWarpRequestTests
    {
        private static Dictionary<string, object> Args(object rate, object mode = null, bool withMode = false)
        {
            Dictionary<string, object> args = new Dictionary<string, object>();
            if (rate != null || withMode)
                args["rate"] = rate;
            if (mode != null || withMode)
                args["mode"] = mode;
            return args;
        }

        private static void AssertBadRequest(Dictionary<string, object> args)
        {
            BridgeException error = Assert.ThrowsExactly<BridgeException>(() => FreeWarpRequest.Read(args));
            Assert.AreEqual("bad_request", error.Code);
        }

        [TestMethod]
        public void Read_RateAndNoMode_IsRails()
        {
            FreeWarpRequest request = FreeWarpRequest.Read(Args(100.0));

            Assert.AreEqual(100.0, request.Rate);
            Assert.IsTrue(request.Rails);
        }

        [TestMethod]
        public void Read_ModeNames_AreTheTwoModes()
        {
            Assert.IsTrue(FreeWarpRequest.Read(Args(100.0, "rails")).Rails);
            Assert.IsFalse(FreeWarpRequest.Read(Args(4.0, "physics")).Rails);
        }

        [TestMethod]
        public void Read_RateOne_IsAccepted()
        {
            Assert.AreEqual(1.0, FreeWarpRequest.Read(Args(1.0)).Rate);
        }

        [TestMethod]
        public void Read_NoRate_IsBadRequest()
        {
            AssertBadRequest(Args(null));
            AssertBadRequest(new Dictionary<string, object> { ["mode"] = "rails" });
        }

        [TestMethod]
        public void Read_RateNotANumberOrBelowOne_IsBadRequest()
        {
            AssertBadRequest(Args("100"));
            AssertBadRequest(Args(true));
            AssertBadRequest(Args(0.5));
            AssertBadRequest(Args(0.0));
            AssertBadRequest(Args(-3.0));
            AssertBadRequest(Args(double.NaN));
            AssertBadRequest(Args(double.PositiveInfinity));
        }

        [TestMethod]
        public void Read_UnknownModeOrNotAString_IsBadRequestAlsoForRateOne()
        {
            AssertBadRequest(Args(100.0, "warp"));
            AssertBadRequest(Args(100.0, "Rails"));
            AssertBadRequest(Args(100.0, 3.0));
            AssertBadRequest(Args(1.0, "warp"));
        }

        [TestMethod]
        public void Read_JsonNullRate_IsNoRate()
        {
            AssertBadRequest(Args(null, "rails", withMode: true));
            AssertBadRequest(Args(null, null, withMode: true));
        }

        [TestMethod]
        public void Read_JsonNullMode_IsModeOmitted()
        {
            FreeWarpRequest withNull = FreeWarpRequest.Read(Args(100.0, null, withMode: true));
            FreeWarpRequest omitted = FreeWarpRequest.Read(Args(100.0));

            Assert.AreEqual(omitted.Rate, withNull.Rate);
            Assert.AreEqual(omitted.Rails, withNull.Rails);
            Assert.IsTrue(withNull.Rails);
        }

        [TestMethod]
        public void Read_RateOneWithJsonNullMode_IsAccepted()
        {
            Assert.AreEqual(1.0, FreeWarpRequest.Read(Args(1.0, null, withMode: true)).Rate);
        }
    }
}
