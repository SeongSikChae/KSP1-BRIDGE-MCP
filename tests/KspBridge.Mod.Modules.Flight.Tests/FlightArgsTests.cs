using KspBridge.Mod.Core;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Flight.Tests
{
    [TestClass]
    public sealed class FlightArgsTests
    {
        private static Dictionary<string, object> With(object partId) => new Dictionary<string, object> { ["part_id"] = partId };

        [TestMethod]
        public void MissingOrNullPartId_IsNull()
        {
            Assert.IsNull(FlightArgs.PartId(new Dictionary<string, object>()));
            Assert.IsNull(FlightArgs.PartId(With(null)));
        }

        [TestMethod]
        public void PartId_IsReadFromAWholeNumberInRange()
        {
            Assert.AreEqual(0u, FlightArgs.PartId(With(0.0)));
            Assert.AreEqual(5u, FlightArgs.PartId(With(5.0)));
            Assert.AreEqual(uint.MaxValue, FlightArgs.PartId(With(4294967295.0)));
        }

        [TestMethod]
        public void BadPartId_IsBadRequest()
        {
            object[] bad = { "7", true, 1.5, -1.0, 4294967296.0, double.NaN, new List<object> { 7.0 } };

            foreach (object value in bad)
            {
                BridgeException error = Assert.ThrowsExactly<BridgeException>(() => FlightArgs.PartId(With(value)), value.ToString());

                Assert.AreEqual("bad_request", error.Code, value.ToString());
                Assert.AreEqual("'part_id' must be an integer from 0 to 4294967295", error.Message, value.ToString());
            }
        }
    }
}
