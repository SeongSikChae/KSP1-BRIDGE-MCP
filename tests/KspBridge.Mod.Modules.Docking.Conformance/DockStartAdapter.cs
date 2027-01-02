using System;
using System.Collections.Generic;
using System.Globalization;

namespace KspBridge.Mod.Modules.Docking.Conformance
{
    /// <summary>
    /// R03-R9: starts the step dock on the facts of each line. The line format is in <c>lean/Oracles/R03R9.lean</c>.
    /// </summary>
    internal sealed class DockStartAdapter : ILineAdapter
    {
        private const int TargetWord = 4;
        private const string ReadyState = "Ready";
        private const string OtherState = "Disengage";

        // Any step input will do: the line says what port, if any, it names.
        private static readonly DockArgs Args = DockArgs.Read(new Dictionary<string, object>
        {
            ["part_id"] = 1d,
            ["module_index"] = 0d,
        });

        public string Answer(string[] words)
        {
            DockPort controlPort = null;
            if (words.Length <= TargetWord
                || !LineWords.TryBool(words[0], out bool isOnSurface)
                || !LineWords.TryBool(words[1], out bool isUncontrollable)
                || !TryNumber(words[2], out double axialDistanceM)
                || (words[3] != "-" && !TryPort(words[3], out controlPort))
                || !TryTarget(words, out DockTarget target))
                return null;

            FactsDockWorld world = new FactsDockWorld(target, controlPort, isOnSurface, !isUncontrollable, axialDistanceM);
            WriteTrackingPlanScope plan = new WriteTrackingPlanScope();
            return LineWords.Outcome(() => DockStart.Run(world, plan, Args), () => world.IsWritten || plan.IsWritten);
        }

        private static bool TryTarget(string[] words, out DockTarget target)
        {
            target = null;
            int count = words.Length - TargetWord;
            switch (words[TargetWord])
            {
                case "none":
                    return count == 1;
                case "body":
                case "vessel":
                    target = DockTarget.NotAPort();
                    return count == 1;
                case "unloaded":
                    target = DockTarget.UnloadedPort();
                    return count == 1;
                case "port":
                    if (count != 3
                        || !LineWords.TryBool(words[TargetWord + 1], out bool isAtSameBody)
                        || !TryPort(words[TargetWord + 2], out DockPort port))
                        return false;
                    target = DockTarget.LoadedPort(port, new object(), isAtSameBody, isOnRails: false);
                    return true;
                default:
                    return false;
            }
        }

        private static bool TryPort(string word, out DockPort port)
        {
            port = null;
            string[] values = word.Split(':');
            if (values.Length != 6
                || !LineWords.TryBool(values[0], out bool isReady)
                || !LineWords.TryBool(values[2], out bool isGendered)
                || !LineWords.TryBool(values[3], out bool isFemale)
                || !LineWords.TryBool(values[4], out bool hasSnapRotation)
                || !TryNumber(values[5], out double snapOffset))
                return false;

            string[] nodeTypes = values[1].Split(new[] { '+' }, StringSplitOptions.RemoveEmptyEntries);
            port = new DockPort(new object(), isReady ? ReadyState : OtherState, nodeTypes, isGendered, isFemale,
                hasSnapRotation, snapOffset);
            return true;
        }

        private static bool TryNumber(string word, out double number)
            => double.TryParse(word, NumberStyles.AllowLeadingSign | NumberStyles.AllowDecimalPoint,
                CultureInfo.InvariantCulture, out number);
    }
}
