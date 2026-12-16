using KspBridge.Server.Contracts;
using ModelContextProtocol.Server;
using System.ComponentModel;
using System.Text.Json.Nodes;

[assembly: KspBridgeModule("editor")]

namespace KspBridge.Server.Modules.Editor
{
    /// <summary>
    /// VAB/SPH editor (paired with the mod's editor module): enter/leave, part catalog, the ship being built, craft
    /// save/load/new, and assembly editing (root, attach, remove, replace, move, part settings, stages).
    /// </summary>
    [McpServerToolType]
    public sealed class EditorTools
    {
        private const string Discards = "Unsaved changes in the editor are discarded; call editor_save first to keep them.";

        private readonly IBridgeClient bridge;

        public EditorTools(IBridgeClient bridge) => this.bridge = bridge;

        private async Task<string> Call(string op, JsonObject? args, CancellationToken cancellationToken)
            => (await bridge.CallAsync("editor", op, args, cancellationToken)).ToJson();

        [McpServerTool(Name = "editor_enter", Destructive = true)]
        [Description("Open the VAB or SPH editor from the space center, or switch facility while in the editor (reloads the editor scene). " +
                     "Check get_status first: someone else's flight may be running. Then call wait_ready; it answers with scene=EDITOR once ready. " +
                     Discards)]
        public Task<string> EditorEnter(
            [Description("VAB or SPH")] string facility,
            CancellationToken cancellationToken = default)
            => Call("enter", new JsonObject { ["facility"] = facility }, cancellationToken);

        [McpServerTool(Name = "editor_leave", Destructive = true)]
        [Description("Leave the editor for the space center. Then call wait_ready; it answers with scene=SPACECENTER once ready. " + Discards)]
        public Task<string> EditorLeave(CancellationToken cancellationToken = default)
            => Call("leave", null, cancellationToken);

        [McpServerTool(Name = "editor_list_parts", ReadOnly = true, Idempotent = true)]
        [Description("List parts available in the current game (unresearched parts are left out in career/science). Each part has name, " +
                     "title, category, attach sizes, dry mass (t), cost, resources, engine thrust/Isp (vacuum and sea level) and propellants, " +
                     "and module names. Returns total matches and one page sorted by category then name.")]
        public Task<string> EditorListParts(
            [Description("Category name, case-insensitive (e.g. Pods, FuelTank, Engine, Control, Structural, Aero, Utility, Science, Electrical, Coupling, Payload, Ground, Thermal, Communication)")] string? category = null,
            [Description("Case-insensitive text in the part name or title")] string? search = null,
            [Description("Page size, 1-200 (default 50)")] int? limit = null,
            [Description("Index of the first part (default 0)")] int? offset = null,
            CancellationToken cancellationToken = default)
        {
            JsonObject args = new();
            if (category is not null)
                args["category"] = category;
            if (search is not null)
                args["search"] = search;
            if (limit is not null)
                args["limit"] = limit;
            if (offset is not null)
                args["offset"] = offset;
            return Call("parts", args, cancellationToken);
        }

        [McpServerTool(Name = "editor_get_ship", ReadOnly = true, Idempotent = true)]
        [Description("Describe the ship being built in the editor: name, facility, part count, mass, and per part its id (craftID), " +
                     "parent id, attach (stack/surface) and node ids, stage, symmetry partners and pos: the part origin [x, y, z] in " +
                     "editor scene coordinates, m (the same value as the part's pos in the saved craft file). An empty editor gives " +
                     "part_count 0.")]
        public Task<string> EditorGetShip(CancellationToken cancellationToken = default)
            => Call("ship", null, cancellationToken);

        [McpServerTool(Name = "editor_get_crew", ReadOnly = true, Idempotent = true)]
        [Description("The crew assignment of the ship in the editor: parts lists every crewable part (id and name as in editor_get_ship) " +
                     "with its seats numbered from 0, each with the seated crew name, trait (the game's stored trait, e.g. Pilot) and " +
                     "type (Crew or Tourist), or null when empty; available lists the roster members who can still be seated " +
                     "(type Crew or Tourist, status Available, not seated in the ship) with name, trait and type. An empty editor " +
                     "gives an empty parts list.")]
        public Task<string> EditorGetCrew(CancellationToken cancellationToken = default)
            => Call("crew", null, cancellationToken);

        [McpServerTool(Name = "editor_assign_crew", Destructive = false)]
        [Description("Seat a crew member in a crewable part of the ship in the editor: part id, crew name and seat number (0 up; omitted " +
                     "means the empty seat with the smallest number). The name must be one from editor_get_crew available, exactly " +
                     "as written. Refused when the name is not in the roster, is not Crew or Tourist, is not Available, the part is not " +
                     "in the ship or has no seats, the seat does not exist or is taken, the part has no empty seat, or the crew member " +
                     "already sits somewhere in the ship (call editor_remove_crew first; seating them again in the seat they " +
                     "already hold changes nothing). A refused call leaves the assignment unchanged. Answers like editor_get_crew. " +
                     "The editor crew assignment is not stored in the craft file, so loading a craft returns it to the game's " +
                     "default crew fill.")]
        public Task<string> EditorAssignCrew(
            [Description("Part id (id in editor_get_crew)")] long id,
            [Description("Crew name from editor_get_crew available")] string crew,
            [Description("Seat number; default is the empty seat with the smallest number")] int? seat = null,
            CancellationToken cancellationToken = default)
        {
            JsonObject args = new() { ["id"] = id, ["crew"] = crew };
            if (seat is not null)
                args["seat"] = seat;
            return Call("assign_crew", args, cancellationToken);
        }

        [McpServerTool(Name = "editor_remove_crew", Destructive = false)]
        [Description("Take a seated crew member out of the ship in the editor, leaving the seat empty. Refused when that name is not " +
                     "seated in the ship. A refused call leaves the assignment unchanged. Answers like editor_get_crew.")]
        public Task<string> EditorRemoveCrew(
            [Description("Crew name from a seat in editor_get_crew")] string crew,
            CancellationToken cancellationToken = default)
            => Call("remove_crew", new JsonObject { ["crew"] = crew }, cancellationToken);

        [McpServerTool(Name = "editor_save", Destructive = false)]
        [Description("Save the ship to the current save's Ships/<facility>/<name>.craft and return the path. An existing file is " +
                     "only replaced with overwrite=true. Names with / \\ : * ? \" < > |, '..' or edge spaces are refused, never rewritten.")]
        public Task<string> EditorSave(
            [Description("Craft name; default is the ship's current name")] string? name = null,
            [Description("Replace an existing craft file of that name")] bool overwrite = false,
            CancellationToken cancellationToken = default)
        {
            JsonObject args = new() { ["overwrite"] = overwrite };
            if (name is not null)
                args["name"] = name;
            return Call("save", args, cancellationToken);
        }

        [McpServerTool(Name = "editor_load", Destructive = true)]
        [Description("Load a craft into the editor, replacing the ship being built. Looks in the current save's Ships/<facility> first, " +
                     "then the stock Ships/<facility>; see editor_list_crafts. An unreadable craft or one with parts that are not " +
                     "installed is refused before the current ship is touched. " + Discards)]
        public Task<string> EditorLoad(
            [Description("Craft name without .craft (stock example: Kerbal X)")] string name,
            [Description("VAB or SPH folder to look in; default is the current editor")] string? facility = null,
            CancellationToken cancellationToken = default)
        {
            JsonObject args = new() { ["name"] = name };
            if (facility is not null)
                args["facility"] = facility;
            return Call("load", args, cancellationToken);
        }

        [McpServerTool(Name = "editor_new", Destructive = true)]
        [Description("Start a new empty ship in the current editor (reloads the editor scene; then call wait_ready). " + Discards)]
        public Task<string> EditorNew(CancellationToken cancellationToken = default)
            => Call("new", null, cancellationToken);

        // ---- assembly editing ----

        private const string EditAnswer = "On success returns changed part ids, removed ids (remove/replace), symmetry_cleared " +
                                          "(set_root), dropped_held_part and the ship as editor_get_ship shows it. A refused edit " +
                                          "leaves the ship unchanged. Stage numbers are renumbered 0.. after every edit; use the " +
                                          "numbers from the latest answer.";

        private static readonly TimeSpan EditPoll = TimeSpan.FromMilliseconds(50);
        private static readonly TimeSpan EditTimeout = TimeSpan.FromSeconds(10);

        /// <summary>
        /// Runs a ship-changing op: the mod applies it and answers {edit, pending}; the final answer comes from edit_result
        /// once the editor has settled (the game finishes loading parts and sorting stages on later frames).
        /// </summary>
        private async Task<string> Edit(string op, JsonObject args, CancellationToken cancellationToken)
        {
            BridgeResult result = await bridge.CallAsync("editor", op, args, cancellationToken);
            if (!IsPending(result))
                return result.ToJson();
            JsonNode edit = result.Data!["edit"]!.DeepClone();
            DateTime deadline = DateTime.UtcNow + EditTimeout;
            while (true)
            {
                await Task.Delay(EditPoll, cancellationToken);
                result = await bridge.CallAsync("editor", "edit_result", new JsonObject { ["edit"] = edit.DeepClone() }, cancellationToken);
                if (!IsPending(result))
                    return result.ToJson();
                if (DateTime.UtcNow > deadline)
                    return BridgeResult.Failure("not_ready", "edit " + edit.ToJsonString() + " has not finished within " + EditTimeout.TotalSeconds +
                        " s; it finishes (or rolls back) on its own: check the ship with editor_get_ship before editing again").ToJson();
            }
        }

        private static bool IsPending(BridgeResult result)
            => result.Ok && result.Data is JsonObject data && data["pending"] is JsonValue pending && pending.TryGetValue(out bool p) && p;

        private static JsonArray Vec(double[] v) => new JsonArray(v.Select(x => (JsonNode?)JsonValue.Create(x)).ToArray());

        [McpServerTool(Name = "editor_place_root", Destructive = false)]
        [Description("Place the first (root) part of an empty ship by part name (see editor_list_parts). Refused when the ship already " +
                     "has parts (use editor_new first, or editor_set_root). " + EditAnswer)]
        public Task<string> EditorPlaceRoot(
            [Description("Part name (internal name from editor_list_parts)")] string part,
            [Description("Stage for a staged part (engine, decoupler, parachute...): an existing stage number or the highest + 1 (0 when there are no stages); default is a new stage that fires first. Refused for unstaged parts.")] int? stage = null,
            CancellationToken cancellationToken = default)
        {
            JsonObject args = new() { ["part"] = part };
            if (stage is not null)
                args["stage"] = stage;
            return Edit("place_root", args, cancellationToken);
        }

        [McpServerTool(Name = "editor_set_root", Destructive = false)]
        [Description("Make another part of the ship the root, with the game's own re-root (attachments flip direction; symmetry that " +
                     "no longer fits is cleared and listed in symmetry_cleared). Refused for parts that cannot be root. " + EditAnswer)]
        public Task<string> EditorSetRoot(
            [Description("Part id (craftID from editor_get_ship)")] long id,
            CancellationToken cancellationToken = default)
            => Edit("set_root", new JsonObject { ["id"] = id }, cancellationToken);

        [McpServerTool(Name = "editor_attach_node", Destructive = false)]
        [Description("Attach a new part to a free stack node (e.g. top, bottom) of a part in the ship. When the target is in a symmetry " +
                     "group, every member gets a copy and the copies form a symmetry group. Nodes of different sizes are allowed (see " +
                     "sizes in editor_list_parts). Refused for a used or missing node, or a part without nodes. " + EditAnswer)]
        public Task<string> EditorAttachNode(
            [Description("Id of the part to attach to")] long target,
            [Description("Node of the target part (e.g. bottom)")] string target_node,
            [Description("Part name to add")] string part,
            [Description("Node of the new part to use; default is the free node facing the target node")] string? node = null,
            [Description("Stage for a staged part; see editor_place_root")] int? stage = null,
            CancellationToken cancellationToken = default)
        {
            JsonObject args = new() { ["target"] = target, ["target_node"] = target_node, ["part"] = part };
            if (node is not null)
                args["node"] = node;
            if (stage is not null)
                args["stage"] = stage;
            return Edit("attach_node", args, cancellationToken);
        }

        [McpServerTool(Name = "editor_attach_surface", Destructive = false)]
        [Description("Attach a new part to the surface of a part, at a height along the target's axis and an angle around it (0° = the " +
                     "target's local +Z, clockwise seen from above). When the target is itself attached to the side of another part " +
                     "(e.g. a radial decoupler), height and angle are measured along and around that part's own axis, which differs " +
                     "from the ship's axis. symmetry 2-8 places that many copies evenly around the axis as one " +
                     "symmetry group. On a target that is itself in a symmetry group the part is copied to every member (symmetry must " +
                     "then be 1). Refused when the target does not accept surface parts, the part cannot be surface-attached, no " +
                     "surface is found there, or that surface of the target is covered by another part of the ship. The ray comes from outside the ship along the angle direction and cannot " +
                     "come from elsewhere, so it is also refused when the ray first hits a part farther out that does not touch the " +
                     "target's surface. " + EditAnswer)]
        public Task<string> EditorAttachSurface(
            [Description("Id of the part to attach to")] long target,
            [Description("Part name to add")] string part,
            [Description("Height in m along the target's up axis from its origin (default 0)")] double height = 0,
            [Description("Angle in degrees around the axis (default 0)")] double angle = 0,
            [Description("Radial symmetry count 1-8 (default 1)")] int symmetry = 1,
            [Description("Stage for a staged part; see editor_place_root")] int? stage = null,
            CancellationToken cancellationToken = default)
        {
            JsonObject args = new() { ["target"] = target, ["part"] = part, ["height"] = height, ["angle"] = angle, ["symmetry"] = symmetry };
            if (stage is not null)
                args["stage"] = stage;
            return Edit("attach_surface", args, cancellationToken);
        }

        [McpServerTool(Name = "editor_attach_link", Destructive = false)]
        [Description("Attach one strut (strutConnector) or fuel line (fuelLine) to the surface of the start part and join it to the end part. " +
                     "The spot on the start part is the one editor_attach_surface finds for start with the same height and angle and " +
                     "symmetry 1 (height and angle are measured the same way, including when start is attached to the side of another part). " +
                     "A ray of 10 m is shot from that spot toward the origin of the end part; the part is joined only when the first part the ray " +
                     "hits is the end part. Only one part is attached: no symmetry or stage is taken, and when start is in a symmetry group it is " +
                     "attached to start only. Read the joined end part as link_end of that part in editor_get_ship. A fuel line makes the " +
                     "end part draw fuel from the start part, so fuel flows from start toward end. Refused when part is not strutConnector " +
                     "or fuelLine, start or end is not in the ship, end is start, start does not accept surface parts or has no surface at " +
                     "that height and angle, or the ray does not first hit the end part (another part is in the way, or the end part is " +
                     "farther than 10 m). " + EditAnswer)]
        public Task<string> EditorAttachLink(
            [Description("Id of the part to attach the strut or fuel line to")] long start,
            [Description("Part name to add: strutConnector or fuelLine")] string part,
            [Description("Id of the part to join it to")] long end,
            [Description("Height in m along start's up axis from its origin (default 0)")] double height = 0,
            [Description("Angle in degrees around the axis (default 0)")] double angle = 0,
            CancellationToken cancellationToken = default)
            => Edit("attach_link", new JsonObject { ["start"] = start, ["part"] = part, ["end"] = end, ["height"] = height, ["angle"] = angle }, cancellationToken);

        [McpServerTool(Name = "editor_remove", Destructive = true)]
        [Description("Remove a part with its symmetry partners and everything attached below them; removed lists their ids. The root " +
                     "cannot be removed (use editor_new). " + EditAnswer)]
        public Task<string> EditorRemove(
            [Description("Part id")] long id,
            CancellationToken cancellationToken = default)
            => Edit("remove", new JsonObject { ["id"] = id }, cancellationToken);

        [McpServerTool(Name = "editor_replace", Destructive = true)]
        [Description("Replace a part (and its symmetry partners) with another part at the same place: attached by the same node name " +
                     "(or surface) to the same parent; stack children move onto the new part's node of the same name; surface " +
                     "children keep their position and may float off a smaller part. New parts get new ids; the old ids are in " +
                     "removed. Stage: kept when both are staged, a new first stage when only the new one is. Refused when a node or " +
                     "surface rule does not fit. " + EditAnswer)]
        public Task<string> EditorReplace(
            [Description("Part id to replace")] long id,
            [Description("Part name of the replacement")] string part,
            CancellationToken cancellationToken = default)
            => Edit("replace", new JsonObject { ["id"] = id, ["part"] = part }, cancellationToken);

        [McpServerTool(Name = "editor_move", Destructive = false)]
        [Description("Move (offset, in the parent part's axes) and/or turn (Euler degrees about the part's own axes) a part with " +
                     "everything attached below it. Attachments are kept; symmetry partners move symmetrically (radial: turned " +
                     "about the axis, mirror: reflected). The root cannot be moved. " + EditAnswer)]
        public Task<string> EditorMove(
            [Description("Part id")] long id,
            [Description("[x, y, z] metres in the parent's axes")] double[]? offset = null,
            [Description("[x, y, z] degrees about the part's own axes")] double[]? rotate = null,
            CancellationToken cancellationToken = default)
        {
            JsonObject args = new() { ["id"] = id };
            if (offset is not null)
                args["offset"] = Vec(offset);
            if (rotate is not null)
                args["rotate"] = Vec(rotate);
            return Edit("move", args, cancellationToken);
        }

        [McpServerTool(Name = "editor_get_part_settings", ReadOnly = true, Idempotent = true)]
        [Description("Settings of a part that the editor lets a player change: resources (amount, max, tweakable) and module fields " +
                     "with an editor control (type float/bool/option/cycle, value, min/max/step or options), e.g. thrust limiter, " +
                     "gimbal, decoupler ejection force.")]
        public Task<string> EditorGetPartSettings(
            [Description("Part id")] long id,
            CancellationToken cancellationToken = default)
            => Call("part_settings", new JsonObject { ["id"] = id }, cancellationToken);

        [McpServerTool(Name = "editor_get_actions", ReadOnly = true, Idempotent = true)]
        [Description("Actions of a part that can be put in action groups, each with its module (module name and module_index, " +
                     "null for the part itself), action name, display title and the groups it is in. Action groups already set in a " +
                     "craft show here. Put an action in a group or take it out with editor_set_action_groups using this module_index " +
                     "and action. Groups named stage, sas and rcs can be in the list but editor_set_action_groups cannot add or " +
                     "remove them.")]
        public Task<string> EditorGetActions(
            [Description("Part id from editor_get_ship")] long id,
            CancellationToken cancellationToken = default)
            => Call("actions", new JsonObject { ["id"] = id }, cancellationToken);

        [McpServerTool(Name = "editor_set_action_groups", Destructive = false)]
        [Description("Put an action of a part in action groups and/or take it out of them: add the groups in add, remove those in " +
                     "remove; other groups the action is in stay. Name the action with the module_index and action of " +
                     "editor_get_actions (omit module_index for the part's own actions). Group names are the 14 groups of the " +
                     "action_group step: \"1\" to \"10\", gear, light, brakes, abort; no other name is accepted (not stage, sas or " +
                     "rcs). Pass at least one group in add or remove, and not the same group in both. Adding a group the action " +
                     "is already in or removing one it is not in is fine and changes nothing. Symmetry partners get the same " +
                     "change unless symmetry=false; a part whose settings do not map actions to its symmetry partners " +
                     "(mapActionsToSymmetryParts false, e.g. grip pads) changes only itself. Refused (nothing changes) for an " +
                     "unknown part or action, an unknown group name, groups the game keeps locked at the editor's facility " +
                     "level, or when nothing is to change. Answers parts: the part asked for first, then each symmetry partner " +
                     "changed, each like editor_get_actions. The assignment is stored in the craft when saved, and after launch " +
                     "the action_group step with that group name runs the action.")]
        public Task<string> EditorSetActionGroups(
            [Description("Part id from editor_get_ship")] long id,
            [Description("Action name from editor_get_actions")] string action,
            [Description("module_index from editor_get_actions; omit for the part's own actions")] int? module_index = null,
            [Description("Group names to add to: \"1\"-\"10\", gear, light, brakes, abort")] string[]? add = null,
            [Description("Group names to remove from: \"1\"-\"10\", gear, light, brakes, abort")] string[]? remove = null,
            [Description("Change the symmetry partners' same action too (default true)")] bool symmetry = true,
            CancellationToken cancellationToken = default)
        {
            JsonObject args = new() { ["id"] = id, ["action"] = action, ["symmetry"] = symmetry };
            if (module_index is not null)
                args["module_index"] = module_index;
            if (add is not null)
                args["add"] = Names(add);
            if (remove is not null)
                args["remove"] = Names(remove);
            return Call("set_action_groups", args, cancellationToken);
        }

        private static JsonArray Names(string[] names) => new JsonArray(names.Select(x => (JsonNode?)JsonValue.Create(x)).ToArray());

        [McpServerTool(Name = "editor_set_part_settings", Destructive = false)]
        [Description("Change resource amounts (0..max) and/or module fields of editor_get_part_settings. Values out of range or " +
                     "unknown settings are refused before anything changes. Symmetry partners get the same values unless " +
                     "symmetry=false. " + EditAnswer)]
        public Task<string> EditorSetPartSettings(
            [Description("Part id")] long id,
            [Description("[{\"name\": resource, \"amount\": number}]")] JsonArray? resources = null,
            [Description("[{\"module\": name or \"module_index\": n, \"field\": name, \"value\": number|bool|string}]")] JsonArray? fields = null,
            [Description("Apply to symmetry partners too (default true)")] bool symmetry = true,
            CancellationToken cancellationToken = default)
        {
            JsonObject args = new() { ["id"] = id, ["symmetry"] = symmetry };
            if (resources is not null)
                args["resources"] = resources.DeepClone();
            if (fields is not null)
                args["fields"] = fields.DeepClone();
            return Edit("set_part_settings", args, cancellationToken);
        }

        [McpServerTool(Name = "editor_get_stages", ReadOnly = true, Idempotent = true)]
        [Description("Staging of the ship: stages from the first to fire (highest number) to the last (0), each with its staged parts " +
                     "(engines, decouplers, parachutes...). Numbers match stage in editor_get_ship.")]
        public Task<string> EditorGetStages(CancellationToken cancellationToken = default)
            => Call("stages", null, cancellationToken);

        [McpServerTool(Name = "editor_set_stage", Destructive = false)]
        [Description("Move a staged part (with its symmetry partners) to another stage: an existing stage number or the highest + 1 " +
                     "for a new stage that fires first. Empty stages disappear and stages are renumbered 0... Refused for unstaged " +
                     "parts. " + EditAnswer)]
        public Task<string> EditorSetStage(
            [Description("Part id")] long id,
            [Description("Target stage")] int stage,
            CancellationToken cancellationToken = default)
            => Edit("set_stage", new JsonObject { ["id"] = id, ["stage"] = stage }, cancellationToken);

        [McpServerTool(Name = "editor_swap_stages", Destructive = false)]
        [Description("Exchange the order of two existing, different stages. " + EditAnswer)]
        public Task<string> EditorSwapStages(
            [Description("Stage number")] int a,
            [Description("Other stage number")] int b,
            CancellationToken cancellationToken = default)
            => Edit("swap_stages", new JsonObject { ["a"] = a, ["b"] = b }, cancellationToken);

        [McpServerTool(Name = "editor_list_crafts", ReadOnly = true, Idempotent = true)]
        [Description("List saved crafts of a facility: name, source (save or stock) and part count.")]
        public Task<string> EditorListCrafts(
            [Description("VAB or SPH; required outside the editor, default is the current editor")] string? facility = null,
            CancellationToken cancellationToken = default)
        {
            JsonObject args = new();
            if (facility is not null)
                args["facility"] = facility;
            return Call("crafts", args, cancellationToken);
        }
    }
}
