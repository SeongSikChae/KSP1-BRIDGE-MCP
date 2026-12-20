using KspBridge.Server.Contracts;

// Pairs with the mod's control module. Its MCP tools are in ControlTools (set_sas, set_rcs); the Planner also puts its step types
// (throttle, attitude, attitude_off, stage, action_group) into a plan with submit_plan and reads their params from list_step_types.
[assembly: KspBridgeModule("control")]
