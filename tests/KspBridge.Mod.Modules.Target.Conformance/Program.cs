using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Text;

namespace KspBridge.Mod.Modules.Target.Conformance
{
    /// <summary>Answers the lines of one oracle input, one after another in their order.</summary>
    internal interface ILineAdapter
    {
        /// <summary>The output line for an input line; null when the line cannot be read.</summary>
        /// <param name="words">The words of the line, split at single blanks.</param>
        /// <param name="lineNumber">Counted from 1.</param>
        string Answer(string[] words, int lineNumber);
    }

    internal static class Program
    {
        private static int Main(string[] args)
        {
            ILineAdapter adapter = args.Length == 3 ? AdapterFor(args[0]) : null;
            if (adapter == null)
            {
                Console.Error.WriteLine("usage: <adapter> <R01-R6|R01-R7|R01-R14|R01-R15|R01-R17> <input file> <output file>");
                return 2;
            }

            string inputPath = args[1];
            string outputPath = args[2];
            try
            {
                if (File.Exists(outputPath))
                    File.Delete(outputPath);

                List<string> inputLines = SplitLines(File.ReadAllText(inputPath));
                StringBuilder output = new StringBuilder();
                for (int i = 0; i < inputLines.Count; i++)
                {
                    string answer = adapter.Answer(inputLines[i].Split(' '), i + 1);
                    if (answer == null)
                    {
                        Console.Error.WriteLine("line " + (i + 1).ToString(CultureInfo.InvariantCulture) + " cannot be read: "
                            + inputLines[i]);
                        return 1;
                    }
                    output.Append(answer).Append('\n');
                }

                File.WriteAllText(outputPath, output.ToString(), new UTF8Encoding(false));
                return 0;
            }
            catch (Exception e) when (e is IOException || e is UnauthorizedAccessException)
            {
                Console.Error.WriteLine(e.Message);
                return 1;
            }
        }

        private static ILineAdapter AdapterFor(string requirement)
        {
            switch (requirement)
            {
                case "R01-R6":
                    return new MalformedRequestAdapter();
                case "R01-R7":
                    return new UntargetableAdapter();
                case "R01-R14":
                    return new RelativeValuesAdapter();
                case "R01-R15":
                    return new PortValuesAdapter();
                case "R01-R17":
                    return new ClosestUnavailableAdapter();
                default:
                    return null;
            }
        }

        private static List<string> SplitLines(string text)
        {
            List<string> lines = new List<string>(text.Split('\n'));
            if (lines.Count > 0 && lines[lines.Count - 1].Length == 0)
                lines.RemoveAt(lines.Count - 1);
            for (int i = 0; i < lines.Count; i++)
                lines[i] = lines[i].TrimEnd('\r');
            return lines;
        }
    }
}
