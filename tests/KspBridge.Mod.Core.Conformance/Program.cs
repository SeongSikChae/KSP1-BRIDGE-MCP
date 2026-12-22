using System;
using System.IO;
using System.Text;

namespace KspBridge.Mod.Core.Conformance
{
    internal static class Program
    {
        private static int Main(string[] args)
        {
            GenerationSwaps swaps = GenerationSwaps.None;
            if (args.Length == 3 && args[0] == "--reload")
                swaps = GenerationSwaps.Reload;
            else if (args.Length == 3 && args[0] == "--legacy")
                swaps = GenerationSwaps.Legacy;
            else if (args.Length == 3 && args[0] == "--lost")
                swaps = GenerationSwaps.Lost;
            else if (args.Length != 2)
            {
                Console.Error.WriteLine("usage: <adapter> [--reload | --legacy | --lost] <input file> <output file>");
                return 2;
            }

            string inputPath = args[args.Length - 2];
            string outputPath = args[args.Length - 1];
            try
            {
                if (File.Exists(outputPath))
                    File.Delete(outputPath);

                AdapterRun run = SpaceCenterAdapter.Run(File.ReadAllText(inputPath), swaps, out string error);
                if (run == null)
                {
                    Console.Error.WriteLine(error);
                    return 1;
                }

                File.WriteAllText(outputPath, string.Concat(Array.ConvertAll(run.OutputLines, line => line + "\n")), new UTF8Encoding(false));
                Console.WriteLine(run.Summary);
                return 0;
            }
            catch (Exception e) when (e is IOException || e is UnauthorizedAccessException)
            {
                Console.Error.WriteLine(e.Message);
                return 1;
            }
        }
    }
}
