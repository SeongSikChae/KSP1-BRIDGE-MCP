using System;
using System.IO;
using System.Text;

namespace KspBridge.Mod.Modules.Monitor.Conformance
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
            try
            {
                if (File.Exists(outputPath))
                    File.Delete(outputPath);

                string[] outputLines = TouchdownAdapter.Run(File.ReadAllText(inputPath), out string error);
                if (outputLines == null)
                {
                    Console.Error.WriteLine(error);
                    return 1;
                }

                File.WriteAllText(outputPath, string.Concat(Array.ConvertAll(outputLines, line => line + "\n")), new UTF8Encoding(false));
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
