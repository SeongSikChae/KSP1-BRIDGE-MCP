using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Control.Tests
{
    /// <summary>
    /// A vessel's RCS as set_rcs sees it. Every interface read and write is counted or recorded; the public fields are the test's
    /// own view and are not counted.
    /// </summary>
    internal sealed class FakeRcsVessel : IRcsVessel
    {
        public bool RcsOn;
        public bool Rails;
        public bool CanControl = true;

        public int Reads { get; private set; }

        public List<string> Writes { get; } = new List<string>();

        public bool RcsEnabled
        {
            get
            {
                Reads++;
                return RcsOn;
            }
        }

        public bool OnRails
        {
            get
            {
                Reads++;
                return Rails;
            }
        }

        public bool Controllable
        {
            get
            {
                Reads++;
                return CanControl;
            }
        }

        public void SetRcsEnabled(bool enabled)
        {
            Writes.Add("SetRcsEnabled(" + enabled + ")");
            RcsOn = enabled;
        }
    }
}
