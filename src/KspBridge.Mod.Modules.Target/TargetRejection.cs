using KspBridge.Mod.Core;

namespace KspBridge.Mod.Modules.Target
{
    /// <summary>
    /// The bad_request answers of set_target and clear_target for a target that cannot be set. The message of each reason why
    /// something cannot be targeted holds that reason's phrase and no other reason's: does not exist, active vessel, not loaded,
    /// not a docking port, too far, cannot be targeted.
    /// </summary>
    internal static class TargetRejection
    {
        public static BridgeException PlanRunning() => BridgeException.BadRequest(
            "a plan is running; the target cannot be changed until it ends (abort_plan to stop it)");

        public static BridgeException VesselMissing(uint vesselId) => BridgeException.BadRequest(
            "vessel " + vesselId + " does not exist");

        public static BridgeException VesselIsActive(uint vesselId) => BridgeException.BadRequest(
            "vessel " + vesselId + " is the active vessel");

        public static BridgeException PartMissing(uint partId) => BridgeException.BadRequest(
            "part " + partId + " does not exist");

        public static BridgeException PartOfActiveVessel(uint partId) => BridgeException.BadRequest(
            "part " + partId + " belongs to the active vessel");

        public static BridgeException PartNotLoaded(uint partId) => BridgeException.BadRequest(
            "part " + partId + " belongs to a vessel that is not loaded");

        public static BridgeException NotDockingPort(uint partId, double moduleIndex) => BridgeException.BadRequest(
            "module " + moduleIndex + " of part " + partId + " is not a docking port");

        public static BridgeException PortTooFar(uint partId, double maxDistanceM) => BridgeException.BadRequest(
            "the docking port of part " + partId + " is too far: more than " + maxDistanceM + " m away");

        /// <summary>The name the caller gave is not repeated, so it cannot bring another reason's phrase into the message.</summary>
        public static BridgeException BodyMissing() => BridgeException.BadRequest(
            "the celestial body does not exist (names are case-sensitive)");

        public static BridgeException BodyNotTargetable(string name) => BridgeException.BadRequest(
            name + " cannot be targeted: it is the body being orbited or one that body orbits");
    }
}
