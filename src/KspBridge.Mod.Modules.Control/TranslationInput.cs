namespace KspBridge.Mod.Modules.Control
{
    /// <summary>The values of one set_rcs translation: the three axes (each -1 to 1, not all 0) and how long to hold them in game seconds.</summary>
    internal sealed class TranslationInput
    {
        public TranslationInput(double x, double y, double z, double durationS)
        {
            X = x;
            Y = y;
            Z = z;
            DurationS = durationS;
        }

        public double X { get; }

        public double Y { get; }

        public double Z { get; }

        public double DurationS { get; }
    }
}
