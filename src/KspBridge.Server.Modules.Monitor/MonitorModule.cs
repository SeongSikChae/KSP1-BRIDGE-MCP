using KspBridge.Server.Contracts;

// Pairs with the mod's monitor module. It has no MCP tools: the plan's abort_on turns the overheat, tumble and flip aborts on or off,
// and the warnings are events of get_flight_events.
[assembly: KspBridgeModule("monitor")]
