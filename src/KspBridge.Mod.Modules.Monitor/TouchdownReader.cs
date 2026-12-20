using KspBridge.Mod.Modules.Flight;

namespace KspBridge.Mod.Modules.Monitor
{
    /// <summary>Reads the active vessel into a <see cref="TouchdownFrame"/> (game side), the same reading get_flight uses.</summary>
    internal sealed class TouchdownReader
    {
        /// <summary>Null when there is no active vessel.</summary>
        public TouchdownFrame Read()
        {
            Vessel vessel = FlightGlobals.ActiveVessel;
            if (vessel == null)
                return null;

            FlightData data = FlightSnapshot.TakeBasic(vessel);
            return new TouchdownFrame(data.Situation, data.Body, data.Latitude, data.Longitude, data.SurfaceSpeed, data.VerticalSpeed);
        }
    }
}
