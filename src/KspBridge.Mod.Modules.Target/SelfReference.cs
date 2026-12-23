namespace KspBridge.Mod.Modules.Target
{
    /// <summary>The own reference point and axis that values relative to a target are measured from.</summary>
    internal static class SelfReference
    {
        /// <summary>
        /// The node of the control reference part's docking port with the smallest module number; the vessel's reference
        /// transform when that part has no docking port or there is no control reference part.
        /// </summary>
        public static Pose Choose(OwnControlFacts control)
        {
            if (control.ControlPartPorts.Count == 0)
                return control.ReferenceTransform;

            PortPose first = control.ControlPartPorts[0];
            foreach (PortPose port in control.ControlPartPorts)
                if (port.ModuleIndex < first.ModuleIndex)
                    first = port;
            return first.Node;
        }
    }
}
