namespace KspBridge.Mod.Modules.Maneuver
{
    /// <summary>The target of the active vessel as far as planning a node towards it cares.</summary>
    internal sealed class RendezvousTarget
    {
        private RendezvousTarget(bool isBody, bool isSameBody, bool isOnSurface)
        {
            IsBody = isBody;
            IsSameBody = isSameBody;
            IsOnSurface = isOnSurface;
        }

        /// <summary>A celestial body.</summary>
        public static RendezvousTarget Body() => new RendezvousTarget(true, false, false);

        /// <summary>A vessel, or the vessel of a docking port.</summary>
        /// <param name="isSameBody">The orbit it is on now goes around the body of the reference orbit; false without one.</param>
        /// <param name="isOnSurface">It is landed, splashed or on the launch pad.</param>
        public static RendezvousTarget Craft(bool isSameBody, bool isOnSurface) => new RendezvousTarget(false, isSameBody, isOnSurface);

        public bool IsBody { get; }
        public bool IsSameBody { get; }
        public bool IsOnSurface { get; }
    }

    /// <summary>Why no rendezvous node can be planned, without the game.</summary>
    internal static class RendezvousRefusal
    {
        /// <summary>The message of the first reason that applies; null when none does.</summary>
        /// <param name="target">Null without a target.</param>
        /// <param name="reference">Null when there is no reference orbit.</param>
        public static string Judge(RendezvousTarget target, ReferenceOrbit reference)
        {
            if (target == null)
                return "no target is set; set a vessel or a docking port as the target with set_target";
            if (target.IsBody)
                return "the target is a celestial body; the target must be a vessel or a docking port";
            if (reference == null || !target.IsSameBody)
                return "the target vessel is not in the same sphere of influence as the reference orbit";
            if (target.IsOnSurface)
                return "the target vessel is on the surface; it must be in flight";
            if (!(reference.Eccentricity < 1))
                return "the reference orbit is open (eccentricity 1 or more)";
            return null;
        }
    }
}
