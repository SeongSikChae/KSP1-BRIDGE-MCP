using KspBridge.Mod.Modules.Flight;
using System.Collections.Generic;
using System.Globalization;

namespace KspBridge.Mod.Modules.Target.Conformance
{
    /// <summary>
    /// R01-R14: reads the target of each line's game and writes the distance and the two speeds. The line format is in
    /// <c>lean/Oracles/R01R14.lean</c>.
    /// </summary>
    internal sealed class RelativeValuesAdapter : ILineAdapter
    {
        public string Answer(string[] words, int lineNumber)
        {
            FactsWorld world;
            if (words.Length == 1 && words[0] == "none")
                world = new FactsWorld();
            else
            {
                LineReader reader = new LineReader(words, 0);
                if (!reader.TryOwnControl(out OwnControlFacts control) || !reader.TryVector(out Vec targetPosition)
                    || !reader.TryVector(out Vec activeVelocity) || !reader.TryVector(out Vec targetVelocity) || !reader.IsAtEnd)
                    return null;
                world = FactsWorld.Observing(control, TargetIdentity.Vessel(2, "Target"),
                    TargetStateFacts.VesselOrBody(targetPosition, new[] { targetVelocity }), activeVelocity);
            }

            Dictionary<string, object> answer = new TargetCommands(world, isPlanRunning: false).Get();
            return Word(answer["distance_m"]) + " " + Word(answer["relative_speed_mps"]) + " " + Word(answer["closing_speed_mps"]);
        }

        /// <summary>A number of an answer, or its null, as an output word.</summary>
        public static string Word(object value)
            => value == null ? "null" : ((double)value).ToString("R", CultureInfo.InvariantCulture);
    }
}
