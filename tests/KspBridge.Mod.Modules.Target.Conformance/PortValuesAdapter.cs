using KspBridge.Mod.Modules.Flight;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Target.Conformance
{
    /// <summary>
    /// R01-R15: reads the target of each line's game and writes the port values. The line format is in
    /// <c>lean/Oracles/R01R15.lean</c>.
    /// </summary>
    internal sealed class PortValuesAdapter : ILineAdapter
    {
        public string Answer(string[] words, int lineNumber)
        {
            LineReader reader = new LineReader(words, 1);
            if (!reader.TryOwnControl(out OwnControlFacts control) || !reader.TryVector(out Vec targetPosition)
                || !reader.TryVector(out Vec targetAxis) || !reader.IsAtEnd)
                return null;

            TargetIdentity target;
            TargetStateFacts state = TargetStateFacts.VesselOrBody(targetPosition, new Vec[0]);
            switch (words[0])
            {
                case "vessel":
                    target = TargetIdentity.Vessel(2, "Target");
                    break;
                case "port":
                    target = TargetIdentity.Port(2, 200, 0, "Target");
                    state = TargetStateFacts.Port(new Pose(targetPosition, targetAxis), new Vec[0]);
                    break;
                case "body":
                    target = TargetIdentity.Body("Duna");
                    break;
                default:
                    return null;
            }

            FactsWorld world = FactsWorld.Observing(control, target, state, Vec.Zero);
            var port = (Dictionary<string, object>)new TargetCommands(world, isPlanRunning: false).Get()["port"];
            return port == null
                ? "null"
                : RelativeValuesAdapter.Word(port["axial_distance_m"]) + " " + RelativeValuesAdapter.Word(port["lateral_offset_m"])
                    + " " + RelativeValuesAdapter.Word(port["axis_angle_deg"]);
        }
    }
}
