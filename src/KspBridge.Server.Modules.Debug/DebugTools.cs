using KspBridge.Server.Contracts;
using ModelContextProtocol.Server;
using System.ComponentModel;
using System.Text.Json;
using System.Text.Json.Nodes;

[assembly: KspBridgeModule("debug")]

namespace KspBridge.Server.Modules.Debug
{
    /// <summary>
    /// Verification helpers (paired with the mod's debug module). They change the scene: check get_status first,
    /// someone else's flight may be running. A running plan ends with end_reason scene_change or new_flight.
    /// </summary>
    [McpServerToolType]
    public sealed class DebugTools
    {
        private readonly IBridgeClient bridge;

        public DebugTools(IBridgeClient bridge) => this.bridge = bridge;

        [McpServerTool(Name = "debug_launch", Destructive = true)]
        [Description("Launch a saved or stock craft (Ships/VAB or Ships/SPH) to the launch site. Crew: in the editor scene it takes over the " +
                     "editor crew assignment (set with editor_assign_crew): a part of the launched craft whose id and name both match a part " +
                     "of the current editor ship gets that part's seats from the assignment, and the other parts get the game's default crew fill; " +
                     "in every other scene the default crew fill is used. Loads the flight scene; " +
                     "then call wait_ready; it answers with scene=FLIGHT once ready. Check get_status first: this replaces the current flight.")]
        public async Task<string> DebugLaunch(
            [Description("Craft name without .craft (stock example: Kerbal X)")] string craft = "Kerbal X",
            [Description("VAB or SPH")] string facility = "VAB",
            [Description("Launch site; default LaunchPad (VAB) or Runway (SPH)")] string? site = null,
            CancellationToken cancellationToken = default)
        {
            JsonObject args = new() { ["craft"] = craft, ["facility"] = facility };
            if (site is not null)
                args["site"] = site;
            return (await bridge.CallAsync("debug", "launch", args, cancellationToken)).ToJson();
        }

        [McpServerTool(Name = "debug_revert", Destructive = true)]
        [Description("Revert the current flight to launch. Reloads the flight scene; then call wait_ready.")]
        public async Task<string> DebugRevert(CancellationToken cancellationToken)
            => (await bridge.CallAsync("debug", "revert", null, cancellationToken)).ToJson();

        private static readonly TimeSpan OrbitPoll = TimeSpan.FromMilliseconds(50);

        /// <summary>Above the mod's own 10 s time-out, so the mod's answer normally comes first.</summary>
        private static readonly TimeSpan OrbitTimeout = TimeSpan.FromSeconds(15);

        [McpServerTool(Name = "debug_set_orbit", Destructive = true)]
        [Description("Put the active vessel on an orbit (the game's set-orbit cheat) for testing: periapsis now, given apoapsis and " +
                     "periapsis altitudes above sea level and inclination. Answers when the game shows the orbit (situation ORBITING, " +
                     "Ap/Pe within 1 km); not_ready if that does not happen within 10 s or outside a ready flight scene. bad_request " +
                     "for an unknown body, apoapsis below periapsis, periapsis inside the atmosphere or not above the highest terrain " +
                     "(or that height unknown), apoapsis outside the sphere of influence, or while a plan is running (abort_plan first; " +
                     "nothing is changed).")]
        public async Task<string> DebugSetOrbit(
            [Description("Apoapsis altitude above sea level (m)")] double apoapsis_m,
            [Description("Periapsis altitude above sea level (m)")] double periapsis_m,
            [Description("Inclination (degrees)")] double inclination_deg = 0,
            [Description("Celestial body internal name, case-insensitive; default is the vessel's current body")] string? body = null,
            CancellationToken cancellationToken = default)
        {
            JsonObject args = new() { ["apoapsis_m"] = apoapsis_m, ["periapsis_m"] = periapsis_m, ["inclination_deg"] = inclination_deg };
            if (body is not null)
                args["body"] = body;
            BridgeResult result = await bridge.CallAsync("debug", "set_orbit.start", args, cancellationToken);
            if (!IsPending(result))
                return result.ToJson();
            JsonNode request = result.Data!["request"]!.DeepClone();
            DateTime deadline = DateTime.UtcNow + OrbitTimeout;
            while (true)
            {
                await Task.Delay(OrbitPoll, cancellationToken);
                result = await bridge.CallAsync("debug", "set_orbit.result", new JsonObject { ["request"] = request.DeepClone() }, cancellationToken);
                if (!IsPending(result))
                    return result.ToJson();
                if (DateTime.UtcNow > deadline)
                    return BridgeResult.Failure("not_ready", "set_orbit request " + request.ToJsonString() + " has not finished within " +
                        OrbitTimeout.TotalSeconds + " s").ToJson();
            }
        }

        private static bool IsPending(BridgeResult result)
            => result.Ok && result.Data is JsonObject data && data["pending"] is JsonValue pending && pending.TryGetValue(out bool p) && p;

        [McpServerTool(Name = "debug_list_vessels", ReadOnly = true, Idempotent = true)]
        [Description("List the vessels the game has loaded for testing, in the space center or the flight scene: id (persistentId, for " +
                     "debug_switch_vessel), name, type, situation, body, loaded (in the scene, so switchable without a reload), owned, " +
                     "active, distance_m from the active vessel. In the space center active is always false and distance_m is null. " +
                     "Changes nothing. not_ready outside the space center and a ready flight scene.")]
        public async Task<string> DebugListVessels(CancellationToken cancellationToken)
            => (await bridge.CallAsync("debug", "list_vessels", null, cancellationToken)).ToJson();

        [McpServerTool(Name = "debug_switch_vessel", Destructive = true)]
        [Description("Make a loaded, owned vessel the active vessel without reloading the scene; running and waiting plans go on " +
                     "after the switch, but a step that works only on the active vessel fails (step_failed) when its plan's vessel is " +
                     "not the active one. Answers {id, name, already}. bad_request for an unknown id, a vessel that is not loaded " +
                     "(far away) or not owned, or when the game does not allow switching now (in atmosphere, under acceleration, moving " +
                     "over the surface, about to crash, on a ladder) unless force=true, which skips only that check. not_ready outside a " +
                     "ready flight scene. get_status may show ready=false for one physics frame after the switch.")]
        public async Task<string> DebugSwitchVessel(
            [Description("Vessel id from debug_list_vessels (an integer 0..4294967295)")] double id,
            [Description("Switch even when the game's save check would refuse it")] bool force = false,
            CancellationToken cancellationToken = default)
            => (await bridge.CallAsync("debug", "switch_vessel", new JsonObject { ["id"] = id, ["force"] = force }, cancellationToken)).ToJson();

        [McpServerTool(Name = "debug_fly_vessel", Destructive = true)]
        [Description("Open the flight scene again with an owned vessel as the active vessel, also a vessel far away that debug_switch_vessel " +
                     "cannot reach (the Tracking Station's Fly). Works in the space center and in the flight scene. Saves persistent first. " +
                     "Answers {id, name, reloading}: reloading true means the flight scene is being opened with that vessel, so call " +
                     "wait_ready afterwards (it answers with scene=FLIGHT once ready); reloading false means the vessel was already the " +
                     "active vessel and nothing changed. A running plan ends with end_reason new_flight. not_ready outside the space " +
                     "center and a ready flight scene. bad_request, with nothing changed, for an id that is missing or not an integer " +
                     "0..4294967295, a vessel that does not exist or is not owned, a vessel the game would not save, or, in the flight " +
                     "scene for a vessel that is not active, when the game's save check refuses (in atmosphere, under acceleration, moving " +
                     "over the surface, about to crash, on a ladder; the message names the check result) unless force=true. force=true " +
                     "skips only that check: leaving a vessel that flies in the atmosphere can make the game destroy it and mark its crew dead.")]
        public async Task<string> DebugFlyVessel(
            [Description("Vessel id from debug_list_vessels (an integer 0..4294967295). Required.")] JsonElement? id = null,
            [Description("Open the vessel even when the game's save check would refuse it (flight scene only)")] bool force = false,
            CancellationToken cancellationToken = default)
        {
            JsonObject args = new() { ["force"] = force };
            if (id is JsonElement idValue)
                args["id"] = JsonNode.Parse(idValue.GetRawText());
            return (await bridge.CallAsync("debug", "fly_vessel", args, cancellationToken)).ToJson();
        }

        [McpServerTool(Name = "debug_save", Destructive = true)]
        [Description("Save the current flight to <name>.sfs in this save folder (like F5, default name quicksave; overwrites). Does " +
                     "not write persistent. Allowed in atmosphere and under acceleration; bad_request when the active vessel is destroyed, " +
                     "on a ladder, moving over the surface or about to crash, or for a bad name (letters, digits, '-', '_', spaces, " +
                     "1-64 characters, not 'persistent'). not_ready outside a ready flight scene. Answers {name}.")]
        public async Task<string> DebugSave(
            [Description("Save name; default quicksave")] string? name = null,
            CancellationToken cancellationToken = default)
        {
            JsonObject args = new();
            if (name is not null)
                args["name"] = name;
            return (await bridge.CallAsync("debug", "save", args, cancellationToken)).ToJson();
        }

        [McpServerTool(Name = "debug_load", Destructive = true)]
        [Description("Load <name>.sfs (default quicksave) saved in flight by this game version and open the flight on its saved " +
                     "active vessel; then call wait_ready; it answers with scene=FLIGHT once ready. Accepted in the space center, flight, editor and " +
                     "tracking station; a running plan ends (new_flight). Does not write persistent itself (the game's own save at " +
                     "flight start still happens). bad_request, with nothing changed, for a missing, damaged or non-flight save or one " +
                     "from another game version. Check get_status first: this replaces the current flight.")]
        public async Task<string> DebugLoad(
            [Description("Save name; default quicksave")] string? name = null,
            CancellationToken cancellationToken = default)
        {
            JsonObject args = new();
            if (name is not null)
                args["name"] = name;
            return (await bridge.CallAsync("debug", "load", args, cancellationToken)).ToJson();
        }

        [McpServerTool(Name = "debug_space_center", Destructive = true)]
        [Description("Save and leave the flight for the space center (like the Space Center button). Then call wait_ready.")]
        public async Task<string> DebugSpaceCenter(CancellationToken cancellationToken)
            => (await bridge.CallAsync("debug", "space_center", null, cancellationToken)).ToJson();
    }
}
