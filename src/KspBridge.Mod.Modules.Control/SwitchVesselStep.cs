using KspBridge.Mod.Core;
using System;
using System.Collections.Generic;
using System.Globalization;

namespace KspBridge.Mod.Modules.Control
{
    /// <summary>
    /// Step "switch_vessel": makes the loaded vessel that has a part the active vessel without opening the flight scene again. It
    /// works whether or not the plan's vessel is active or controllable.
    /// </summary>
    internal sealed class SwitchVesselStepType : IStepType
    {
        public const string TypeName = "switch_vessel";

        private const string PartIdKey = "part_id";

        private readonly ISwitchVesselWorld world;

        public SwitchVesselStepType(ISwitchVesselWorld world) => this.world = world;

        public string Name => TypeName;

        public string Describe()
            => "Make the vessel that has a part the active vessel, without opening the flight scene again. params.part_id " +
               "(required): the id of a part (get_parts) on that vessel, looked up when the step starts. Completes on the same " +
               "frame; when that vessel is already active nothing changes. Fails the plan (step_failed), with nothing switched, " +
               "when no loaded vessel has the part or when its vessel is not the player's. A landed vessel left behind is soon " +
               "unloaded, so make this the last step of that vessel's plan. A vessel that is still flying when it is left " +
               "behind may have no terrain around it.";

        public IStepRun Create(Dictionary<string, object> parameters) => new SwitchRun(world, PartId(parameters));

        private static uint PartId(Dictionary<string, object> parameters)
        {
            double value = parameters.Num(PartIdKey, required: true).Value;
            if (!(value >= 0 && value <= uint.MaxValue && value == Math.Floor(value)))
            {
                throw BridgeException.BadRequest("'" + PartIdKey + "' must be an integer from 0 to " + uint.MaxValue
                    + " (got " + value.ToString(CultureInfo.InvariantCulture) + ")");
            }
            return (uint)value;
        }

        private sealed class SwitchRun : IStepRun
        {
            private readonly ISwitchVesselWorld world;
            private readonly uint partId;

            public SwitchRun(ISwitchVesselWorld world, uint partId)
            {
                this.world = world;
                this.partId = partId;
            }

            public void Begin(StepContext context)
            {
                ISwitchVessel target = world.FindByPart(partId)
                    ?? throw new InvalidOperationException("no loaded vessel has the part " + partId);
                if (!target.Owned)
                    throw new InvalidOperationException("the vessel with the part " + partId + " is not the player's");
                if (target.IsActive)
                    return;

                // A landed vessel left far behind is unloaded on this frame, which breaks its joints unless it is on rails.
                ISwitchVessel previous = world.Active;
                if (previous.Landed)
                    previous.GoOnRails();
                target.MakeActive();
            }

            // Done on the frame of Begin: on the next one a landed plan vessel left behind would already be out of range.
            public StepResult Judge(StepContext context) => StepResult.Done;

            public void Control(FlightCtrlState state, StepContext context)
            {
                // No input.
            }

            public void End(string reason)
            {
            }
        }
    }
}
