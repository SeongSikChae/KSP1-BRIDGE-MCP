// Shared by the KspBridge.Server.Modules.Control, KspBridge.Server.Modules.Target, KspBridge.Server.Modules.Tower and
// KspBridge.Server.Modules.Warp tools as
// a linked source file.
using System.Buffers;
using System.Globalization;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace KspBridge.Server.Modules
{
    /// <summary>도구가 받은 값을 Mod 호출의 인자로 바꾼다.</summary>
    internal static class BridgeArguments
    {
        /// <summary>
        /// 값을 원문 그대로 JSON 노드로 만들되, double로 읽으면 무한대가 되는 수(<c>1e400</c>, <c>-1e400</c>)는 원문을 담은 문자열로 바꾼다.
        /// Mod의 JSON 읽기는 이런 수를 읽지 못해 처리기를 부르기 전에 <c>bad_request</c>를 내므로, 문자열로 넘겨 처리기가 "수가 아님"으로 읽게 한다.
        /// 객체·배열 안의 수도 같게 바꾸고, 그 밖의 값은 그대로 둔다. 같은 키가 겹친 객체도 키 순서와 겹침을 그대로 두어,
        /// 어느 값을 쓸지는 Mod의 읽기가 정한다.
        /// </summary>
        public static JsonNode? FromElement(JsonElement value)
        {
            ArrayBufferWriter<byte> buffer = new ArrayBufferWriter<byte>();
            using (Utf8JsonWriter writer = new Utf8JsonWriter(buffer))
                WriteElement(writer, value);
            return JsonNode.Parse(buffer.WrittenSpan);
        }

        private static void WriteElement(Utf8JsonWriter writer, JsonElement element)
        {
            switch (element.ValueKind)
            {
                case JsonValueKind.Object:
                    writer.WriteStartObject();
                    foreach (JsonProperty property in element.EnumerateObject())
                    {
                        writer.WritePropertyName(property.Name);
                        WriteElement(writer, property.Value);
                    }
                    writer.WriteEndObject();
                    break;
                case JsonValueKind.Array:
                    writer.WriteStartArray();
                    foreach (JsonElement item in element.EnumerateArray())
                        WriteElement(writer, item);
                    writer.WriteEndArray();
                    break;
                case JsonValueKind.Number:
                    string text = element.GetRawText();
                    bool isInfinite = double.IsInfinity(double.Parse(text, NumberStyles.Float, CultureInfo.InvariantCulture));
                    if (isInfinite)
                        writer.WriteStringValue(text);
                    else
                        writer.WriteRawValue(text);
                    break;
                default:
                    element.WriteTo(writer);
                    break;
            }
        }
    }
}
