using KspBridge.Server.Contracts;
using ModelContextProtocol.Server;
using System.ComponentModel;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace KspBridge.Server.Modules.Control
{
    /// <summary>Control of the active vessel outside a plan (paired with the mod's control module).</summary>
    [McpServerToolType]
    public sealed class ControlTools
    {
        private readonly IBridgeClient bridge;

        public ControlTools(IBridgeClient bridge) => this.bridge = bridge;

        [McpServerTool(Name = "set_sas", Destructive = false)]
        [Description("Turn the SAS (stability assist) of the active vessel on or off and set its mode, without a plan (flight scene " +
                     "only). state \"on\" turns SAS on; state \"off\" turns it off. mode picks the SAS mode and is taken with state " +
                     "\"on\" only; it is one of 10 names: stability, prograde, retrograde, normal, antinormal, radial_in, radial_out, " +
                     "target, anti_target, maneuver. Turning SAS on without mode on a vessel whose SAS is off sets stability mode; " +
                     "on a vessel whose SAS is already on it keeps the mode it has. The SAS directions follow the game's speed " +
                     "display mode (the reference: orbit, surface or target); this tool does not change the reference, it only " +
                     "reports it. Answers {sas, mode, reference}: whether SAS is on, the SAS mode name right after the call (null " +
                     "when SAS is off) and the reference name. The game may change the SAS mode, switch SAS off or change the " +
                     "reference later on its own; read get_flight for the current sas. target and anti_target can be set only " +
                     "when a target is selected in the game, and maneuver only when the vessel has a maneuver node. Outside a " +
                     "ready flight scene: not_ready. While a plan runs: bad_request, nothing changed. bad_request, with nothing " +
                     "changed, also when state is missing or not on or off, mode is not one of the names above, state is off " +
                     "together with mode, the vessel cannot engage SAS, or the vessel cannot set the mode now (its autopilot " +
                     "level, or the target or node it needs, is missing).")]
        public async Task<string> SetSas(
            [Description("\"on\" to turn SAS on, \"off\" to turn it off. Required.")] JsonElement? state = null,
            [Description("SAS mode to set, with state \"on\" only: stability, prograde, retrograde, normal, antinormal, radial_in, " +
                         "radial_out, target, anti_target or maneuver. Omit to keep the current mode (stability when SAS was off).")]
            JsonElement? mode = null,
            CancellationToken cancellationToken = default)
        {
            JsonObject args = new();
            if (state is JsonElement stateValue)
                args["state"] = BridgeArguments.FromElement(stateValue);
            if (mode is JsonElement modeValue)
                args["mode"] = BridgeArguments.FromElement(modeValue);
            return (await bridge.CallAsync("control", "set_sas", args, cancellationToken)).ToJson();
        }

        [McpServerTool(Name = "set_rcs", Destructive = false)]
        [Description("Turn the RCS group of the active vessel on or off and push the vessel with RCS translation, without a plan " +
                     "(flight scene only). state \"on\" turns the RCS group on; state \"off\" turns it off and also stops a running " +
                     "translation. translation starts a translation: it holds the given inputs for duration_s game seconds (game " +
                     "time, not real time), then stops by itself. translation is an object {x, y, z, duration_s}: x is right (+) or " +
                     "left (-), y is up (+) or down (-), z is forward (+, toward the nose) or back (-); each axis is a number from -1 " +
                     "to 1 and an omitted axis is 0, at least one axis must not be 0; duration_s is required and a number greater " +
                     "than 0. A new translation replaces the one that is running. stop_translation true stops a running translation " +
                     "(nothing happens when none runs); false is accepted and changes nothing. Give at least one of state, " +
                     "translation and stop_translation. translation cannot be given with state \"off\" or with stop_translation true. " +
                     "Answers {rcs, translation}: whether the RCS group is on right after the call, and the translation that is " +
                     "running right after the call as {x, y, z, duration_s, end_ut} (end_ut is the game time in UT seconds when it " +
                     "ends), or null when none runs. Translation inputs reach the thrusters only while the RCS group is on; a " +
                     "translation does not stop by itself when RCS later goes off, the vessel goes on rails or becomes " +
                     "uncontrollable. While a translation runs, submit_plan and submit_wait are refused (bad_request); stop it first. " +
                     "Outside a ready flight scene: not_ready. bad_request, with nothing changed, when translation is given while " +
                     "the RCS group is off and the same call has no state \"on\", while the active vessel is on rails, or while it " +
                     "is not controllable; while a plan runs; and for an input that is malformed or out of range.")]
        public async Task<string> SetRcs(
            [Description("\"on\" to turn the RCS group on, \"off\" to turn it off and stop a running translation. Optional.")]
            JsonElement? state = null,
            [Description("Translation to start: {x, y, z, duration_s}. x right(+)/left(-), y up(+)/down(-), z forward(+)/back(-), " +
                         "each -1 to 1 (omitted = 0, not all 0); duration_s game seconds, greater than 0, required. Not with state " +
                         "\"off\" or stop_translation true.")]
            JsonElement? translation = null,
            [Description("true to stop a running translation; false changes nothing. Optional.")]
            JsonElement? stop_translation = null,
            CancellationToken cancellationToken = default)
        {
            JsonObject args = new();
            if (state is JsonElement stateValue)
                args["state"] = BridgeArguments.FromElement(stateValue);
            if (translation is JsonElement translationValue)
                args["translation"] = BridgeArguments.FromElement(translationValue);
            if (stop_translation is JsonElement stopValue)
                args["stop_translation"] = BridgeArguments.FromElement(stopValue);
            return (await bridge.CallAsync("control", "set_rcs", args, cancellationToken)).ToJson();
        }
    }
}
