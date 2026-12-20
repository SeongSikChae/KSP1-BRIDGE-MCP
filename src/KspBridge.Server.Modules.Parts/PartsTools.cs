using KspBridge.Server.Contracts;
using ModelContextProtocol.Server;
using System.ComponentModel;
using System.Text.Json;
using System.Text.Json.Nodes;

[assembly: KspBridgeModule("parts")]

namespace KspBridge.Server.Modules.Parts
{
    /// <summary>Parts of the active vessel (paired with the mod's parts module).</summary>
    [McpServerToolType]
    public sealed class PartsTools
    {
        private readonly IBridgeClient bridge;

        public PartsTools(IBridgeClient bridge) => this.bridge = bridge;

        [McpServerTool(Name = "get_parts", ReadOnly = true, Idempotent = true)]
        [Description("Parts of the active vessel (flight scene only; read-only). For each part it gives the part id, its name and " +
                     "title, the actions that can be run (module_index, module, event, title), its resources (name, amount, max, " +
                     "locked), the deploy state of its deployable modules (solar panels, antennas, radiators) and the state of its " +
                     "docking ports, and the parachute modules (parachutes: one entry per parachute module in module number order, " +
                     "each with module_index, state and safety; a part without a parachute module has an empty list). state is the " +
                     "game's deployment state name (STOWED, ACTIVE, SEMIDEPLOYED, DEPLOYED, CUT); safety is the game's verdict on " +
                     "whether deploying now is safe (SAFE, RISKY, UNSAFE, or NONE when the game has not judged it). " +
                     "Parts come in the vessel's part order. ids selects the parts to answer; omit it, or pass an " +
                     "empty list, for all parts. Run an action with invoke_part_event, passing the part id, module_index and event " +
                     "given here. Outside a ready flight scene: not_ready. bad_request, with nothing " +
                     "answered, when ids is not an array of whole numbers 0..4294967295 or holds an id that is not a part of the " +
                     "active vessel.")]
        public async Task<string> GetParts(
            [Description("Part ids to answer, an array of integers 0..4294967295 taken from an earlier answer, e.g. [1234, 5678]. Omit for all parts.")]
            JsonElement? ids = null,
            CancellationToken cancellationToken = default)
        {
            JsonObject args = new();
            if (ids is JsonElement idsValue)
                args["ids"] = JsonNode.Parse(idsValue.GetRawText());
            return (await bridge.CallAsync("parts", "get", args, cancellationToken)).ToJson();
        }

        [McpServerTool(Name = "invoke_part_event", Destructive = true)]
        [Description("Run one action of one part of the active vessel (flight scene only), e.g. extend a solar panel or an antenna, " +
                     "or undock a docking port. Takes the id, module_index and event exactly as get_parts gave them in a part's events; " +
                     "only an action listed there can be run. Answers {part}: the part as get_parts shows it, read right after the " +
                     "action was started, so results that finish later, such as a deploy animation or a vessel split by an undock, " +
                     "are not waited for: read them again with get_parts. The action is sent to this part only, not to its symmetry " +
                     "counterparts; run it for each part. The game may do nothing for some actions (for example an antenna that would " +
                     "break in the airflow), so check the answer's part. While the active vessel is on rails (get_flight " +
                     "time_warp.on_rails is true), an action that splits the vessel (undock, decouple, release a clamp or a grapple) " +
                     "is listed in get_parts events but refused with bad_request and nothing is run. Works while a plan runs. " +
                     "Outside a ready flight scene: not_ready. bad_request, with nothing run, when id, module_index or event is missing or of the wrong type, " +
                     "id is not a part of the active vessel, the part has no such module number, the module has no such event, the " +
                     "event is not one of the part's actions that can be run (not in the part's events of get_parts), or the event " +
                     "splits the vessel while the active vessel is on rails.")]
        public async Task<string> InvokePartEvent(
            [Description("Part id from get_parts (an integer 0..4294967295). Required.")] JsonElement? id = null,
            [Description("Module number from the part's events in get_parts (an integer 0 or more). Required.")] JsonElement? module_index = null,
            [Description("Event name from the part's events in get_parts, e.g. Extend or Undock. Required.")] JsonElement? @event = null,
            CancellationToken cancellationToken = default)
        {
            JsonObject args = new();
            if (id is JsonElement idValue)
                args["id"] = JsonNode.Parse(idValue.GetRawText());
            if (module_index is JsonElement moduleIndexValue)
                args["module_index"] = JsonNode.Parse(moduleIndexValue.GetRawText());
            if (@event is JsonElement eventValue)
                args["event"] = JsonNode.Parse(eventValue.GetRawText());
            return (await bridge.CallAsync("parts", "invoke", args, cancellationToken)).ToJson();
        }

        [McpServerTool(Name = "transfer_resource", Destructive = false)]
        [Description("Move a resource (e.g. LiquidFuel) from one part of the active vessel to another part of the same vessel, at " +
                     "once in this one call (flight scene only). Takes the part ids as get_parts gave them. Only a transfer " +
                     "that meets the game's transfer rules is done: the resource must be shown by the game on both parts and be one " +
                     "the game transfers (not SolidFuel or IntakeAir, for example), fuel transfer must be unlocked at the research and " +
                     "development facility, the sender must be able to let it flow out and the receiver to take it in, and the " +
                     "crossfeed setting must allow it. A flow " +
                     "lock on the resource (locked in get_parts) does not stop the transfer. The amount is how much to move; omit it, " +
                     "or give more than can be moved, to move as much as can be moved (the smaller of what the sender holds and " +
                     "what the receiver has room for), which may be 0. Answers {moved, from_amount, to_amount}: the amount moved " +
                     "and the amounts of the resource in the sender and the receiver afterwards. Works while a plan runs. Outside " +
                     "a ready flight scene: not_ready. bad_request, with no amount changed, when from_id, to_id or resource is " +
                     "missing or of the wrong type, amount is not a number above 0, an id is not a part of the active vessel, " +
                     "both ids are the same part, a part has no resource of that name (the name is case-sensitive), or the " +
                     "transfer does not meet the rules above (the message says which condition is not met).")]
        public async Task<string> TransferResource(
            [Description("Id of the part to take the resource from, from get_parts (an integer 0..4294967295). Required.")] JsonElement? from_id = null,
            [Description("Id of the part to give the resource to, from get_parts (an integer 0..4294967295). Required.")] JsonElement? to_id = null,
            [Description("Resource name as get_parts shows it in a part's resources, e.g. LiquidFuel; case-sensitive. Required.")] JsonElement? resource = null,
            [Description("Amount to move in the game's units (a number above 0). Omit to move as much as can be moved.")] JsonElement? amount = null,
            CancellationToken cancellationToken = default)
        {
            JsonObject args = new();
            if (from_id is JsonElement fromIdValue)
                args["from_id"] = JsonNode.Parse(fromIdValue.GetRawText());
            if (to_id is JsonElement toIdValue)
                args["to_id"] = JsonNode.Parse(toIdValue.GetRawText());
            if (resource is JsonElement resourceValue)
                args["resource"] = JsonNode.Parse(resourceValue.GetRawText());
            if (amount is JsonElement amountValue)
                args["amount"] = JsonNode.Parse(amountValue.GetRawText());
            return (await bridge.CallAsync("parts", "transfer", args, cancellationToken)).ToJson();
        }
    }
}
