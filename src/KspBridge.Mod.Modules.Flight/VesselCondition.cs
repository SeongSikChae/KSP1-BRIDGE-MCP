using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Flight
{
    /// <summary>A part's temperature over its limit, and whether the skin side decided it.</summary>
    public readonly struct TemperatureRatio
    {
        public TemperatureRatio(double value, bool skin)
        {
            Value = value;
            Skin = skin;
        }

        public double Value { get; }

        /// <summary>True when the skin ratio decided the value; false for the internal ratio (also when both are equal).</summary>
        public bool Skin { get; }
    }

    /// <summary>One part's temperatures and limits as the game reports them.</summary>
    public readonly struct PartTemperatures
    {
        public PartTemperatures(uint id, string name, double temperature, double maxTemp, double skinTemperature, double skinMaxTemp)
        {
            Id = id;
            Name = name;
            Temperature = temperature;
            MaxTemp = maxTemp;
            SkinTemperature = skinTemperature;
            SkinMaxTemp = skinMaxTemp;
        }

        /// <summary>The game's persistentId of the part.</summary>
        public uint Id { get; }

        /// <summary>The part's internal name (partInfo.name).</summary>
        public string Name { get; }

        public double Temperature { get; }
        public double MaxTemp { get; }
        public double SkinTemperature { get; }
        public double SkinMaxTemp { get; }

        public TemperatureRatio? Ratio => VesselCondition.Ratio(Temperature, MaxTemp, SkinTemperature, SkinMaxTemp);
    }

    /// <summary>The values a flight watch looks at: temperature ratio, angular rate and angle of attack (pure).</summary>
    public static class VesselCondition
    {
        /// <summary>Below this surface speed (m/s) the velocity has no usable direction, so there is no angle of attack.</summary>
        private const double MinSurfaceSpeed = 1;

        private const double DegreesPerRadian = 180 / Math.PI;

        /// <summary>
        /// The larger of the internal ratio and the skin ratio. A side whose limit is not above zero is left out; null when neither
        /// has a limit. The internal side wins a tie.
        /// </summary>
        public static TemperatureRatio? Ratio(double temperature, double maxTemp, double skinTemperature, double skinMaxTemp)
        {
            bool hasInternal = maxTemp > 0;
            bool hasSkin = skinMaxTemp > 0;
            if (!hasInternal && !hasSkin)
                return null;
            if (!hasSkin)
                return new TemperatureRatio(temperature / maxTemp, false);
            double skin = skinTemperature / skinMaxTemp;
            if (!hasInternal)
                return new TemperatureRatio(skin, true);
            double inner = temperature / maxTemp;
            return skin > inner ? new TemperatureRatio(skin, true) : new TemperatureRatio(inner, false);
        }

        /// <summary>The part with the largest ratio; null when no part has a ratio. Which of equal parts is returned is not defined.</summary>
        public static PartTemperatures? Hottest(IReadOnlyList<PartTemperatures> parts)
        {
            PartTemperatures? hottest = null;
            double hottestValue = 0;
            for (int i = 0; i < parts.Count; i++)
            {
                TemperatureRatio? ratio = parts[i].Ratio;
                if (!ratio.HasValue)
                    continue;
                if (!hottest.HasValue || ratio.Value.Value > hottestValue)
                {
                    hottest = parts[i];
                    hottestValue = ratio.Value.Value;
                }
            }
            return hottest;
        }

        /// <summary>The size of an angular velocity (rad/s per axis) in degrees per second.</summary>
        public static double AngularRateDps(Vec angularVelocityRadPerS) => angularVelocityRadPerS.Length * DegreesPerRadian;

        /// <summary>The angle (0 to 180°) between the nose and the surface velocity; null when the surface speed is below 1 m/s.</summary>
        public static double? AngleOfAttackDeg(Vec nose, Vec surfaceVelocity)
        {
            if (surfaceVelocity.Length < MinSurfaceSpeed)
                return null;
            double lengths = nose.Length * surfaceVelocity.Length;
            if (lengths == 0)
                return 0;
            return Math.Acos(Math.Max(-1, Math.Min(1, Vec.Dot(nose, surfaceVelocity) / lengths))) * DegreesPerRadian;
        }
    }
}
