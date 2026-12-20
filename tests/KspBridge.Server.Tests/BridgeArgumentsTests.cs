using KspBridge.Server.Modules;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace KspBridge.Server.Tests;

[TestClass]
public sealed class BridgeArgumentsTests
{
    private static JsonElement Element(string json)
    {
        using JsonDocument document = JsonDocument.Parse(json);
        return document.RootElement.Clone();
    }

    [TestMethod]
    [DataRow("1e400", "1e400")]
    [DataRow("-1e400", "-1e400")]
    [DataRow("1E+999", "1E+999")]
    [DataRow("123456789e500", "123456789e500")]
    public void NumberBeyondDoubleRange_BecomesStringWithTheSameText(string json, string expectedText)
    {
        JsonNode? node = BridgeArguments.FromElement(Element(json));

        Assert.AreEqual(JsonValueKind.String, node!.GetValueKind());
        Assert.AreEqual(expectedText, node.GetValue<string>());
    }

    [TestMethod]
    public void NumberBeyondDoubleRange_WrittenAsJsonString()
    {
        JsonNode? node = BridgeArguments.FromElement(Element("1e400"));

        Assert.AreEqual("\"1e400\"", node!.ToJsonString());
    }

    [TestMethod]
    [DataRow("2")]
    [DataRow("0")]
    [DataRow("-1")]
    [DataRow("0.5")]
    [DataRow("1e300")]
    [DataRow("-1.7e308")]
    [DataRow("1e-400")]
    [DataRow("-1e-400")]
    [DataRow("100000")]
    public void NumberThatReadsAsFiniteDouble_StaysNumberWithTheSameText(string json)
    {
        JsonNode? node = BridgeArguments.FromElement(Element(json));

        Assert.AreEqual(JsonValueKind.Number, node!.GetValueKind());
        Assert.AreEqual(json, node.ToJsonString());
    }

    [TestMethod]
    [DataRow("true")]
    [DataRow("false")]
    [DataRow("\"on\"")]
    [DataRow("\"1e400\"")]
    [DataRow("\"\"")]
    public void NonNumberValue_StaysAsItWas(string json)
    {
        JsonNode? node = BridgeArguments.FromElement(Element(json));

        Assert.AreEqual(json, node!.ToJsonString());
    }

    [TestMethod]
    public void Null_StaysNull()
    {
        Assert.IsNull(BridgeArguments.FromElement(Element("null")));
    }

    [TestMethod]
    public void NestedNumbers_OnlyTheOnesBeyondDoubleRangeBecomeStrings()
    {
        JsonNode? node = BridgeArguments.FromElement(Element(
            "{\"x\":1e400,\"y\":-1e400,\"z\":0.5,\"duration_s\":1e-400,\"flag\":true,\"name\":\"1e400\",\"none\":null,\"list\":[1e400,3,\"a\",null,[-1e400]],\"inner\":{\"deep\":1e999,\"ok\":7}}"));

        JsonObject obj = node!.AsObject();
        Assert.AreEqual(JsonValueKind.String, obj["x"]!.GetValueKind());
        Assert.AreEqual("1e400", obj["x"]!.GetValue<string>());
        Assert.AreEqual("-1e400", obj["y"]!.GetValue<string>());
        Assert.AreEqual("0.5", obj["z"]!.ToJsonString());
        Assert.AreEqual(JsonValueKind.Number, obj["duration_s"]!.GetValueKind());
        Assert.AreEqual("1e-400", obj["duration_s"]!.ToJsonString());
        Assert.AreEqual(JsonValueKind.True, obj["flag"]!.GetValueKind());
        Assert.AreEqual("1e400", obj["name"]!.GetValue<string>());
        Assert.IsNull(obj["none"]);
        JsonArray list = obj["list"]!.AsArray();
        Assert.AreEqual("1e400", list[0]!.GetValue<string>());
        Assert.AreEqual(JsonValueKind.Number, list[1]!.GetValueKind());
        Assert.AreEqual("a", list[2]!.GetValue<string>());
        Assert.IsNull(list[3]);
        Assert.AreEqual("-1e400", list[4]!.AsArray()[0]!.GetValue<string>());
        Assert.AreEqual("1e999", obj["inner"]!["deep"]!.GetValue<string>());
        Assert.AreEqual(JsonValueKind.Number, obj["inner"]!["ok"]!.GetValueKind());
    }

    [TestMethod]
    public void ObjectWithRepeatedKey_KeepsOrderAndRepeat()
    {
        const string json = "{\"x\":1,\"x\":0.5,\"duration_s\":1}";

        JsonNode? node = BridgeArguments.FromElement(Element(json));

        Assert.AreEqual(json, node!.ToJsonString());
    }

    [TestMethod]
    public void InnerObjectWithRepeatedKey_KeepsOrderAndRepeat()
    {
        const string json = "{\"translation\":{\"x\":1,\"x\":0.5,\"y\":2},\"z\":3}";

        JsonNode? node = BridgeArguments.FromElement(Element(json));

        Assert.AreEqual(json, node!.ToJsonString());
    }

    [TestMethod]
    public void ObjectInArrayWithRepeatedKey_KeepsOrderAndRepeat()
    {
        const string json = "[{\"x\":1,\"x\":2},[{\"y\":3,\"y\":4}]]";

        JsonNode? node = BridgeArguments.FromElement(Element(json));

        Assert.AreEqual(json, node!.ToJsonString());
    }

    [TestMethod]
    [DataRow("{\"x\":1e400,\"x\":0.5}", "{\"x\":\"1e400\",\"x\":0.5}")]
    [DataRow("{\"x\":0.5,\"x\":1e400}", "{\"x\":0.5,\"x\":\"1e400\"}")]
    [DataRow("{\"a\":{\"x\":-1e400,\"x\":1e999},\"b\":[{\"y\":1,\"y\":2e400}]}", "{\"a\":{\"x\":\"-1e400\",\"x\":\"1e999\"},\"b\":[{\"y\":1,\"y\":\"2e400\"}]}")]
    public void RepeatedKeyWithNumberBeyondDoubleRange_OnlyThatNumberBecomesString(string json, string expected)
    {
        JsonNode? node = BridgeArguments.FromElement(Element(json));

        Assert.AreEqual(expected, node!.ToJsonString());
    }

    [TestMethod]
    public void ObjectWithoutNumbersBeyondDoubleRange_KeepsItsText()
    {
        const string json = "{\"x\":0.25,\"duration_s\":3,\"list\":[1,2],\"s\":\"t\"}";

        JsonNode? node = BridgeArguments.FromElement(Element(json));

        Assert.AreEqual(json, node!.ToJsonString());
    }
}
