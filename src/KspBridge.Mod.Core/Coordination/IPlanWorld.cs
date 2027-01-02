namespace KspBridge.Mod.Core
{
    /// <summary>The vessels plans run on, as the Coordinator sees them.</summary>
    public interface IPlanWorld
    {
        /// <summary>Null outside flight.</summary>
        IPlanVessel Active { get; }

        /// <summary>The loaded vessel that has the part; null when there is none.</summary>
        IPlanVessel FindByPart(uint partId);

        /// <summary>The game is in rails time warp.</summary>
        bool RailsWarp { get; }
    }

    /// <summary>One vessel object, with one instance per object: two are the same vessel only when they are the same reference.</summary>
    public interface IPlanVessel
    {
        /// <summary>persistentId; the last value once the vessel is destroyed.</summary>
        uint Id { get; }

        /// <summary>The last value once the vessel is destroyed.</summary>
        string Name { get; }

        /// <summary>Null in tests and once the vessel is destroyed.</summary>
        Vessel Vessel { get; }

        bool Controllable { get; }

        /// <summary>The vessel is out of the game's physics simulation; false once it is destroyed.</summary>
        bool OnRails { get; }

        /// <summary>Distance to the active vessel (m) when this vessel is out of physics range, otherwise null.</summary>
        double? OutOfRangeDistanceM { get; }
    }
}
