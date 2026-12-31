using KspBridge.Server.Contracts;
using ModelContextProtocol.Protocol;
using ModelContextProtocol.Server;
using System.ComponentModel;
using System.Text.Json;
using System.Text.Json.Nodes;

[assembly: KspBridgeModule("tower")]

namespace KspBridge.Server.Modules.Tower
{
    /// <summary>The catch towers of the space center (paired with the mod's tower module).</summary>
    [McpServerToolType]
    public sealed class TowerTools
    {
        private const string Answer =
            "Answers {towers, limits}. towers: the two towers in number order, each with tower (1 or 2), latitude_deg, " +
            "longitude_deg, heading_deg (compass direction from the pillar to the catch point), ground_altitude_m, " +
            "catch_altitude_m (altitude of the catch point halfway between the arms), state (the arm state: open, no part " +
            "prepared and the arms open or opening; armed, waiting for the prepared part to meet the limits; closing; or " +
            "holding) and caught ({vessel_id, vessel} of the held vessel while holding, otherwise null); an empty list when " +
            "there are no towers. limits: height_m, offset_m, surface_mps and tilt_deg, the catch limits of both towers, " +
            "given also without towers. ";

        private const string SceneChange =
            "Leaving the flight scene, reverting or loading a save removes both towers. ";

        private const string Readiness =
            "not_ready outside the flight scene, while a scene is loading, before the flight scene is ready, or without an active " +
            "vessel.";

        private readonly IBridgeClient bridge;

        public TowerTools(IBridgeClient bridge) => this.bridge = bridge;

        [McpServerTool(Name = "create_tower", Destructive = false)]
        [Description("Builds the two catch towers of the space center at their fixed sites, each a pillar with two open arms " +
                     "(flight scene only). Takes no arguments. When the towers are already there, nothing is built or changed. " +
                     "To catch a vessel: create_tower, then catch_vessel with a part of it while it is still above the tower, " +
                     "then wait for the event vessel_caught or catch_missed (wait_flight_events), release_vessel to let go, and " +
                     "delete_tower to remove the towers. " + SceneChange + Answer + Readiness)]
        public async Task<string> CreateTower(CancellationToken cancellationToken = default)
            => await CallAsync("create", new JsonObject(), cancellationToken);

        [McpServerTool(Name = "delete_tower", Destructive = true)]
        [Description("Removes both catch towers of the space center (flight scene only). Takes no arguments; having no towers " +
                     "is not an error. bad_request, with both towers kept, while either tower is closing its arms or holding a " +
                     "vessel. " + Answer + Readiness)]
        public async Task<string> DeleteTower(CancellationToken cancellationToken = default)
            => await CallAsync("delete", new JsonObject(), cancellationToken);

        [McpServerTool(Name = "get_tower", ReadOnly = true, Idempotent = true)]
        [Description("Reads the two catch towers of the space center and the catch limits (flight scene only; read-only). Takes " +
                     "no arguments. " + Answer + Readiness)]
        public async Task<string> GetTower(CancellationToken cancellationToken = default)
            => await CallAsync("get", new JsonObject(), cancellationToken);

        [McpServerTool(Name = "catch_vessel", Destructive = false)]
        [Description("Prepares one catch tower to catch the vessel that has a part (flight scene only; create_tower first). The " +
                     "answer shows that tower armed, not yet caught: wait for the event vessel_caught or catch_missed, or read " +
                     "get_tower. Calling it again for the same tower replaces the prepared part; each tower has its own. " +
                     "When the limits below are met, the tower closes its arms by itself, without another call, and holds the " +
                     "vessel where it is, landed and recoverable, until release_vessel. " +
                     "Limits, all at once and boundaries included: the center of the prepared part is from the height of the " +
                     "catch point (30 m above the ground of the site) to 2 m above it, by difference of altitude; its horizontal " +
                     "distance from the catch point is 1.7 m or less; the vessel's speed over the ground is 1.7 m/s or less; and " +
                     "the angle between the vessel's nose (the direction pitch_deg of get_flight measures) and straight up is " +
                     "5 deg or less. " +
                     "A vessel that can be caught: at the height of the prepared part its outer width, wing-like parts included, " +
                     "is 1.25 m to 3.75 m (not a vessel made with 5 m diameter parts); it reaches no more than 28 m below the " +
                     "center of the prepared part; it weighs 36 t or less, and 5 t or less when the prepared part is less than " +
                     "2.5 m in diameter; and after the limits are met it keeps coming straight down under engine thrust, with its " +
                     "speed within the limit, until it is held. Other vessels are not refused. The tower does not cut the engines: " +
                     "it never changes the throttle. " +
                     "When the prepared part goes down through the height range before the arms have started to close, the event " +
                     "catch_missed is recorded and the tower is no longer armed. When the arms close without getting hold of the " +
                     "vessel, the tower goes back to open without an event. " + SceneChange + Answer +
                     "bad_request, with the towers unchanged, when tower is not 1 or 2, part_id is not an integer 0..4294967295 " +
                     "or no loaded vessel has that part, there are no towers, or the tower is closing or holding. " + Readiness)]
        public async Task<string> CatchVessel(
            RequestContext<CallToolRequestParams> context,
            [Description("Number of the tower that is to catch, 1 or 2")] JsonElement? tower = null,
            [Description("Part id (from get_parts, an integer 0..4294967295) of a part of any loaded vessel")]
            JsonElement? part_id = null,
            CancellationToken cancellationToken = default)
            => await CallAsync("catch", Arguments(context), cancellationToken);

        [McpServerTool(Name = "release_vessel", Destructive = true)]
        [Description("Lets go of the vessel a catch tower holds and opens its arms (flight scene only). The vessel is not set " +
                     "down: it falls from that height, a vessel whose physics is off (on rails) once its physics comes on. The " +
                     "tower catches nothing again until catch_vessel. The tower does not cut the engines. " + Answer +
                     "bad_request, with the towers unchanged, when tower is not 1 or 2, there are no towers, or the tower is not " +
                     "holding. " + Readiness)]
        public async Task<string> ReleaseVessel(
            RequestContext<CallToolRequestParams> context,
            [Description("Number of the tower that is to let go, 1 or 2")] JsonElement? tower = null,
            CancellationToken cancellationToken = default)
            => await CallAsync("release", Arguments(context), cancellationToken);

        private async Task<string> CallAsync(string op, JsonObject args, CancellationToken cancellationToken)
            => (await bridge.CallAsync("tower", op, args, cancellationToken)).ToJson();

        /// <summary>Every argument of the call, also unknown ones and nulls, so that the mod judges them.</summary>
        private static JsonObject Arguments(RequestContext<CallToolRequestParams> context)
        {
            JsonObject args = new();
            if (context.Params?.Arguments is { } arguments)
            {
                foreach (KeyValuePair<string, JsonElement> pair in arguments)
                    args[pair.Key] = BridgeArguments.FromElement(pair.Value);
            }
            return args;
        }
    }
}
