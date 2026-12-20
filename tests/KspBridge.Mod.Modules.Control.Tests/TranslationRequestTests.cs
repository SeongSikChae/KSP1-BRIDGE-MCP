using KspBridge.Mod.Core;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Control.Tests
{
    [TestClass]
    public sealed class TranslationRequestTests
    {
        private static TranslationRequest Read(string json) => TranslationRequest.Read(Json.ParseObject(json));

        private static void BadRequest(string json)
            => Assert.AreEqual("bad_request", Assert.ThrowsExactly<BridgeException>(() => Read(json)).Code);

        [TestMethod]
        public void Read_StateOnOnly_IsOnWithoutTranslationOrStop()
        {
            TranslationRequest request = Read("{\"state\":\"on\"}");

            Assert.AreEqual(true, request.TurnsOn);
            Assert.IsNull(request.Translation);
            Assert.IsFalse(request.StopGiven);
            Assert.IsFalse(request.Stop);
        }

        [TestMethod]
        public void Read_StateOffOnly_IsOff()
        {
            Assert.AreEqual(false, Read("{\"state\":\"off\"}").TurnsOn);
        }

        [TestMethod]
        [DataRow("{\"state\":\"ON\"}")]
        [DataRow("{\"state\":\"\"}")]
        [DataRow("{\"state\":true}")]
        [DataRow("{\"state\":1}")]
        public void Read_StateNotOnOrOff_IsBadRequest(string json) => BadRequest(json);

        [TestMethod]
        public void Read_Translation_GivesTheAxesAndDuration()
        {
            TranslationRequest request = Read("{\"translation\":{\"x\":0.5,\"y\":-1,\"z\":0.25,\"duration_s\":7.5}}");

            Assert.IsNull(request.TurnsOn);
            Assert.AreEqual(0.5, request.Translation.X);
            Assert.AreEqual(-1.0, request.Translation.Y);
            Assert.AreEqual(0.25, request.Translation.Z);
            Assert.AreEqual(7.5, request.Translation.DurationS);
        }

        [TestMethod]
        public void Read_OmittedAxes_AreZero()
        {
            TranslationInput input = Read("{\"translation\":{\"z\":1,\"duration_s\":5}}").Translation;

            Assert.AreEqual(0.0, input.X);
            Assert.AreEqual(0.0, input.Y);
            Assert.AreEqual(1.0, input.Z);
        }

        // A JSON null is an input not given.
        [TestMethod]
        public void Read_NullAxes_AreZero()
        {
            TranslationInput input = Read("{\"translation\":{\"x\":null,\"y\":null,\"z\":1,\"duration_s\":5}}").Translation;

            Assert.AreEqual(0.0, input.X);
            Assert.AreEqual(0.0, input.Y);
            Assert.AreEqual(1.0, input.Z);
        }

        [TestMethod]
        [DataRow("{\"translation\":{\"x\":null,\"y\":null,\"z\":null,\"duration_s\":5}}")]
        [DataRow("{\"translation\":{\"duration_s\":5}}")]
        [DataRow("{\"translation\":{\"x\":0,\"y\":0,\"z\":0,\"duration_s\":5}}")]
        public void Read_NoAxisThatIsNotZero_IsBadRequest(string json) => BadRequest(json);

        [TestMethod]
        [DataRow("{\"translation\":{\"z\":1}}")]
        [DataRow("{\"translation\":{\"z\":1,\"duration_s\":null}}")]
        [DataRow("{\"translation\":{\"z\":1,\"duration_s\":0}}")]
        [DataRow("{\"translation\":{\"z\":1,\"duration_s\":-3}}")]
        [DataRow("{\"translation\":{\"z\":1,\"duration_s\":\"5\"}}")]
        public void Read_DurationMissingNullOrNotAFinitePositiveNumber_IsBadRequest(string json) => BadRequest(json);

        [TestMethod]
        [DataRow("{\"translation\":{\"x\":1.01,\"duration_s\":5}}")]
        [DataRow("{\"translation\":{\"y\":-1.01,\"duration_s\":5}}")]
        [DataRow("{\"translation\":{\"z\":2,\"duration_s\":5}}")]
        [DataRow("{\"translation\":{\"z\":\"1\",\"duration_s\":5}}")]
        [DataRow("{\"translation\":5}")]
        [DataRow("{\"translation\":\"forward\"}")]
        [DataRow("{\"translation\":[1]}")]
        public void Read_TranslationOfTheWrongTypeOrRange_IsBadRequest(string json) => BadRequest(json);

        [TestMethod]
        [DataRow("{\"translation\":{\"x\":-1,\"y\":1,\"z\":-1,\"duration_s\":0.001}}")]
        public void Read_AxesAtTheLimits_AreAccepted(string json)
        {
            TranslationInput input = Read(json).Translation;

            Assert.AreEqual(-1.0, input.X);
            Assert.AreEqual(1.0, input.Y);
            Assert.AreEqual(-1.0, input.Z);
        }

        [TestMethod]
        public void Read_NothingGiven_IsBadRequest() => BadRequest("{}");

        [TestMethod]
        public void Read_AllThreeNull_IsBadRequest() => BadRequest("{\"state\":null,\"translation\":null,\"stop_translation\":null}");

        [TestMethod]
        public void Read_StopFalseOnly_IsGivenWithValueFalse()
        {
            TranslationRequest request = Read("{\"stop_translation\":false}");

            Assert.IsTrue(request.StopGiven);
            Assert.IsFalse(request.Stop);
            Assert.IsNull(request.TurnsOn);
            Assert.IsNull(request.Translation);
        }

        [TestMethod]
        public void Read_StopTrueOnly_IsGivenWithValueTrue()
        {
            TranslationRequest request = Read("{\"stop_translation\":true}");

            Assert.IsTrue(request.StopGiven);
            Assert.IsTrue(request.Stop);
        }

        [TestMethod]
        [DataRow("{\"stop_translation\":\"true\"}")]
        [DataRow("{\"stop_translation\":1}")]
        [DataRow("{\"stop_translation\":{}}")]
        [DataRow("{\"stop_translation\":\"true\",\"state\":\"on\"}")]
        [DataRow("{\"stop_translation\":1,\"translation\":{\"z\":1,\"duration_s\":5}}")]
        public void Read_StopNotABoolean_IsBadRequest(string json) => BadRequest(json);

        [TestMethod]
        public void Read_StopNullWithStateOn_IsStateOnly()
        {
            TranslationRequest request = Read("{\"state\":\"on\",\"stop_translation\":null}");

            Assert.AreEqual(true, request.TurnsOn);
            Assert.IsFalse(request.StopGiven);
        }

        [TestMethod]
        public void Read_StopNullAlone_IsBadRequest() => BadRequest("{\"stop_translation\":null}");

        [TestMethod]
        public void Read_StopFalseWithTranslation_IsAccepted()
        {
            TranslationRequest request = Read("{\"stop_translation\":false,\"translation\":{\"z\":1,\"duration_s\":5}}");

            Assert.IsTrue(request.StopGiven);
            Assert.IsFalse(request.Stop);
            Assert.AreEqual(1.0, request.Translation.Z);
        }

        [TestMethod]
        public void Read_StopTrueWithTranslation_IsBadRequest()
            => BadRequest("{\"stop_translation\":true,\"translation\":{\"z\":1,\"duration_s\":5}}");

        [TestMethod]
        public void Read_StateOffWithTranslation_IsBadRequest()
            => BadRequest("{\"state\":\"off\",\"translation\":{\"z\":1,\"duration_s\":5}}");

        [TestMethod]
        public void Read_StateOnWithTranslation_IsAccepted()
        {
            TranslationRequest request = Read("{\"state\":\"on\",\"translation\":{\"z\":1,\"duration_s\":5}}");

            Assert.AreEqual(true, request.TurnsOn);
            Assert.IsNotNull(request.Translation);
        }

        [TestMethod]
        public void Read_StateOffWithStopTrue_IsAccepted()
        {
            TranslationRequest request = Read("{\"state\":\"off\",\"stop_translation\":true}");

            Assert.AreEqual(false, request.TurnsOn);
            Assert.IsTrue(request.Stop);
        }

        [TestMethod]
        public void Read_NullTranslationWithStateOff_IsStateOnly()
        {
            TranslationRequest request = Read("{\"state\":\"off\",\"translation\":null}");

            Assert.AreEqual(false, request.TurnsOn);
            Assert.IsNull(request.Translation);
        }

        [TestMethod]
        public void Read_NullTranslationWithStopTrue_IsStopOnly()
        {
            TranslationRequest request = Read("{\"translation\":null,\"stop_translation\":true}");

            Assert.IsNull(request.Translation);
            Assert.IsTrue(request.Stop);
        }
    }
}
