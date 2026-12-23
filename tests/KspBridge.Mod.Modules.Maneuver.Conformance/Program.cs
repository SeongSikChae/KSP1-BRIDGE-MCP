using System;
using System.Globalization;
using System.IO;
using System.Text;

namespace KspBridge.Mod.Modules.Maneuver.Conformance
{
    internal static class Program
    {
        private static int Main(string[] args)
        {
            if (args.Length != 2)
            {
                Console.Error.WriteLine("usage: <adapter> <input file> <output file>");
                return 2;
            }

            string inputPath = args[0];
            string outputPath = args[1];
            int lineNumber = 0;
            try
            {
                if (File.Exists(outputPath))
                    File.Delete(outputPath);

                StringBuilder output = new StringBuilder();
                using (StreamReader input = new StreamReader(inputPath, new UTF8Encoding(false)))
                {
                    for (string line = input.ReadLine(); line != null; line = input.ReadLine())
                    {
                        lineNumber++;
                        string answer = RefusalAdapter.Answer(line.Split(' '));
                        if (answer == null)
                            return Fail(lineNumber, "cannot be read: " + line);
                        output.Append(answer).Append('\n');
                    }
                }

                File.WriteAllText(outputPath, output.ToString(), new UTF8Encoding(false));
                return 0;
            }
            catch (Exception e)
            {
                return Fail(lineNumber, e.GetType().Name + ": " + e.Message);
            }
        }

        private static int Fail(int lineNumber, string reason)
        {
            Console.Error.WriteLine("line " + lineNumber.ToString(CultureInfo.InvariantCulture) + ": "
                + reason.Replace('\r', ' ').Replace('\n', ' '));
            return 1;
        }
    }
}
