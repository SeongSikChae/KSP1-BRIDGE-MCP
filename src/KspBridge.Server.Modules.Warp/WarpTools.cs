using KspBridge.Server.Contracts;
using ModelContextProtocol.Server;
using System.ComponentModel;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace KspBridge.Server.Modules.Warp
{
    /// <summary>Time warp of the game outside a plan (paired with the mod's warp module).</summary>
    [McpServerToolType]
    public sealed class WarpTools
    {
        private readonly IBridgeClient bridge;

        public WarpTools(IBridgeClient bridge) => this.bridge = bridge;

        [McpServerTool(Name = "set_time_warp", Destructive = false)]
        [Description("Set the game's time warp without a plan (flight scene only). rate is the requested warp rate (a number, 1 or " +
                     "more) and mode picks the kind of warp: rails (high time warp, the vessel goes on rails) or physics (low time " +
                     "warp, the vessel stays in the physics); mode defaults to rails. rate 1 releases the warp: the game's rate is 1 " +
                     "right after the call, whatever mode is given. A rate above 1 sets the highest step of the requested mode's " +
                     "rate table that is not above rate and not above what the game allows now (the game's settings, altitude, " +
                     "atmosphere, an approaching change of the sphere of influence...), so the step set can be lower than rate. " +
                     "The mode is the requested one whichever mode the game's time warp is in now (read get_flight time_warp); a " +
                     "warp of the other mode is released first. The call also ends a warp-to the game is running by itself. Rails " +
                     "warp takes the vessel onto rails a render frame after the call; read get_flight time_warp a few times to see " +
                     "it. While a vessel that has had a plan and is not the active one is flying within physics range and is burning " +
                     "or inside an atmosphere, rails warp is ruled out: the only rails rate allowed is 1 and a rails warp in effect " +
                     "goes down to rate 1 (physics mode of this tool still works). Answers {rate, mode, requested_rate}: the rate " +
                     "of the step set (1 when released or when only 1 is allowed), the mode set (none when that rate is 1, " +
                     "otherwise rails or physics) and the requested rate. The " +
                     "result of the call and any later lowering of the rate by the game (the vessel enters the atmosphere, a change " +
                     "of the sphere of influence is near, ...) are read from get_flight time_warp; the tool does not raise a rate the " +
                     "game has lowered and does not warp to a time. Outside a ready flight scene: not_ready. While a plan runs: " +
                     "bad_request, nothing changed. While an RCS translation runs (set_rcs), rails warp above 1 is refused " +
                     "(bad_request, nothing changed); physics warp and releasing are accepted. bad_request, with nothing changed, " +
                     "also when rate is missing, not a number or below 1, or mode is not rails or physics.")]
        public async Task<string> SetTimeWarp(
            [Description("Requested warp rate, a number of 1 or more. 1 releases the warp. Required.")] JsonElement? rate = null,
            [Description("\"rails\" (default) or \"physics\". Not used when rate is 1.")] JsonElement? mode = null,
            CancellationToken cancellationToken = default)
        {
            JsonObject args = new();
            if (rate is JsonElement rateValue)
                args["rate"] = BridgeArguments.FromElement(rateValue);
            if (mode is JsonElement modeValue)
                args["mode"] = BridgeArguments.FromElement(modeValue);
            return (await bridge.CallAsync("warp", "set_time_warp", args, cancellationToken)).ToJson();
        }
    }
}
