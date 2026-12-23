using KspBridge.Mod.Modules.Flight;
using System.Globalization;

namespace KspBridge.Mod.Modules.Target.Conformance
{
    /// <summary>
    /// Reads the numbers, vectors and own reference of a line from left to right (the formats in <c>lean/RelativeText.lean</c>).
    /// A read that fails leaves the reader unusable.
    /// </summary>
    internal sealed class LineReader
    {
        private const int DockingPortModuleIndex = 1;

        private readonly string[] words;
        private int next;

        public LineReader(string[] words, int first)
        {
            this.words = words;
            next = first;
        }

        public bool IsAtEnd => next == words.Length;

        public bool TryVector(out Vec vector)
        {
            vector = Vec.Zero;
            if (!TryNumber(out double x) || !TryNumber(out double y) || !TryNumber(out double z))
                return false;
            vector = new Vec(x, y, z);
            return true;
        }

        public bool TryOwnControl(out OwnControlFacts control)
        {
            control = null;
            if (IsAtEnd)
                return false;

            string kind = words[next++];
            PortPose[] ports = new PortPose[0];
            if (kind == "port")
            {
                if (!TryVector(out Vec node) || !TryVector(out Vec forward))
                    return false;
                ports = new[] { new PortPose(DockingPortModuleIndex, new Pose(node, forward)) };
            }
            else if (kind != "ref")
                return false;

            if (!TryVector(out Vec position) || !TryVector(out Vec up))
                return false;
            control = new OwnControlFacts(ports, new Pose(position, up));
            return true;
        }

        private bool TryNumber(out double number)
        {
            number = 0;
            return !IsAtEnd
                && double.TryParse(words[next++], NumberStyles.AllowLeadingSign | NumberStyles.AllowDecimalPoint
                    | NumberStyles.AllowExponent, CultureInfo.InvariantCulture, out number)
                && !double.IsNaN(number) && !double.IsInfinity(number);
        }
    }
}
