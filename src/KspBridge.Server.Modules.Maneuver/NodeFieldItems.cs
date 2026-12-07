namespace KspBridge.Server.Modules.Maneuver
{
    /// <summary>Items of list_node_fields: the fields of a node item and the ut of the get_nodes answer.</summary>
    internal static class NodeFieldItems
    {
        private const string NodeField = "Node item field (the create_node answer and each entry of get_nodes' nodes): ";
        private const string AfterMember = "Member of after, the game's orbit after the node: ";

        public static IReadOnlyList<ListItem> All { get; } =
        [
            new("index", NodeField + "the node's number in UT order, 0 = first."),
            new("ut",
                "Appears in two places. In a node item (the create_node answer and each entry of get_nodes' nodes): the UT of " +
                "the node, in seconds. At the top of the get_nodes answer, next to nodes: the current UT, in seconds."),
            new("in_s", NodeField + "game seconds from now to the node; negative when the node is past."),
            new("prograde_mps",
                NodeField + "the game's prograde component of the node's delta-v at the node, along the velocity, in m/s."),
            new("normal_mps",
                NodeField + "the game's normal component of the node's delta-v at the node, along the orbit normal " +
                "(position × velocity), in m/s."),
            new("radial_mps",
                NodeField + "the game's radial component of the node's delta-v at the node, in the orbit plane and away from " +
                "the body, in m/s."),
            new("dv_mps",
                NodeField + "size of the node's whole delta-v, the length of its prograde, normal and radial components " +
                "together, in m/s."),
            new("burn_time_s",
                NodeField + "estimated time the engines burn for this node, in seconds: for the delta-v left on the first " +
                "node, for the whole delta-v on the others. null when the burn time cannot be estimated or there is no orbit " +
                "after the node."),
            new("burn_start_ut",
                NodeField + "UT at which to start the burn, in seconds: ut − burn_time_s/2. null when the burn time cannot " +
                "be estimated or there is no orbit after the node."),
            new("after",
                NodeField + "the game's orbit after the node; null when there is none, and then after_missing gives the " +
                "reason."),
            new("body", AfterMember + "name of the celestial body that orbit goes around."),
            new("apoapsis_m",
                AfterMember + "altitude of its highest point above sea level, in m; null when the orbit is open."),
            new("periapsis_m", AfterMember + "altitude of its lowest point above sea level, in m."),
            new("eccentricity",
                AfterMember + "how far its shape is from a circle: 0 is circular, below 1 an ellipse, 1 or more an open " +
                "orbit (no unit)."),
            new("inclination_deg",
                AfterMember + "tilt of its orbit plane against the body's equator, in degrees."),
            new("next_apoapsis_ut",
                AfterMember + "UT of the first apoapsis after the node UT on that conic, in seconds; null when the orbit is " +
                "open."),
            new("next_periapsis_ut",
                AfterMember + "UT of the first periapsis after the node UT on that conic, in seconds; null when the orbit is " +
                "open and its periapsis is not after the node UT (already passed at the time of the node)."),
            new("after_missing",
                NodeField + "present only when after is null: the reason there is no orbit after the node."),
            new("remaining_dv_mps",
                "Node item field that only the first node (index 0) has: delta-v still to burn, in m/s; null when there is " +
                "no orbit after the node."),
        ];
    }
}
