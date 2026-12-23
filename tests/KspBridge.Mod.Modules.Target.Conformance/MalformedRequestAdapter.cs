using KspBridge.Mod.Core;
using KspBridge.Mod.Modules.Flight;
using System.Collections.Generic;
using System.Globalization;

namespace KspBridge.Mod.Modules.Target.Conformance
{
    /// <summary>
    /// R01-R6: sends each line as a set_target JSON body to a game in which every id and name can be targeted. The line format is
    /// in <c>lean/Oracles/R01R6.lean</c>.
    /// </summary>
    internal sealed class MalformedRequestAdapter : ILineAdapter
    {
        private const string UnknownMember = "\"color\":1";

        private static readonly string[] Names = { "vessel_id", "part_id", "module_index", "body" };
        private static readonly string[] OtherValues = { "true", "{}", "[]" };

        private int otherValuesGiven;

        public string Answer(string[] words, int lineNumber)
        {
            if (words.Length != Names.Length + 1 || (words[Names.Length] != "0" && words[Names.Length] != "1"))
                return null;

            List<string> members = new List<string>();
            for (int i = 0; i < Names.Length; i++)
            {
                string value;
                if (words[i] == "-")
                {
                    if (lineNumber % 2 == 1)
                        continue;
                    value = "null";
                }
                else if (words[i] == "frac")
                    value = "1.5";
                else if (words[i] == "str")
                    value = "\"Duna\"";
                else if (words[i] == "other")
                    value = OtherValues[otherValuesGiven++ % OtherValues.Length];
                else if (long.TryParse(words[i], NumberStyles.AllowLeadingSign, CultureInfo.InvariantCulture, out long number))
                    value = number.ToString(CultureInfo.InvariantCulture);
                else
                    return null;
                members.Add("\"" + Names[i] + "\":" + value);
            }
            if (words[Names.Length] == "1")
                members.Add(UnknownMember);

            return Send(Json.ParseObject("{" + string.Join(",", members) + "}"), words[2]);
        }

        private static string Send(Dictionary<string, object> args, string moduleIndexWord)
        {
            // A part has the port the request asks for whenever a part can have a module under that number.
            PortPose[] ports = int.TryParse(moduleIndexWord, NumberStyles.None, CultureInfo.InvariantCulture, out int moduleIndex)
                ? new[] { new PortPose(moduleIndex, new Pose(Vec.Zero, new Vec(0, 1, 0))) }
                : new PortPose[0];
            FactsWorld world = new FactsWorld
            {
                VesselIsActive = id => false,
                Part = id => PartFacts.Loaded(false, ports),
                Body = name => new BodyFacts(isMainBody: false, hasOrbit: true, isAboveMainBody: false),
            };

            try
            {
                new TargetCommands(world, isPlanRunning: false).Set(args);
                return "other";
            }
            catch (BridgeException e)
            {
                if (e.Code != "bad_request")
                    return "other";
                return world.TargetChanged ? "bad_request changed" : "bad_request unchanged";
            }
        }
    }
}
