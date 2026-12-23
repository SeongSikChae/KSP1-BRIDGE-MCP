using System;

namespace KspBridge.Mod.Modules.Docking.Conformance
{
    /// <summary>The words both line formats use (<c>lean/Oracles</c>).</summary>
    internal static class LineWords
    {
        public static bool TryBool(string word, out bool value)
        {
            value = word == "1";
            return value || word == "0";
        }

        /// <summary>Runs the start of a step and writes its outcome as an output line.</summary>
        /// <param name="start">The start of the step: throwing means the step failed.</param>
        /// <param name="isWritten">Read after the start: something was written to the game or the plan.</param>
        public static string Outcome(Action start, Func<bool> isWritten)
        {
            string result = "started";
            try
            {
                start();
            }
            catch (Exception)
            {
                result = "failed";
            }
            return result + (isWritten() ? " changed" : " unchanged");
        }
    }
}
