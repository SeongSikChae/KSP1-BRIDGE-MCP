namespace KspBridge.Mod.Modules.Monitor
{
    /// <summary>What one judging frame looks at for touchdown, with no game types in it. Values are as the game gave them.</summary>
    internal sealed class TouchdownFrame
    {
        public TouchdownFrame(string situation, string body, double latitudeDeg, double longitudeDeg, double surfaceMps, double verticalMps)
        {
            Situation = situation;
            Body = body;
            LatitudeDeg = latitudeDeg;
            LongitudeDeg = longitudeDeg;
            SurfaceMps = surfaceMps;
            VerticalMps = verticalMps;
        }

        /// <summary>The game's situation name (LANDED, SPLASHED, FLYING, ...).</summary>
        public string Situation { get; }

        /// <summary>The body's internal name.</summary>
        public string Body { get; }

        public double LatitudeDeg { get; }

        /// <summary>As read; not folded into -180..180.</summary>
        public double LongitudeDeg { get; }

        public double SurfaceMps { get; }

        /// <summary>Positive is up.</summary>
        public double VerticalMps { get; }
    }
}
