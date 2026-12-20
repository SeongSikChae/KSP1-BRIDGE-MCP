using KspBridge.Mod.Core;
using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Control
{
    /// <summary>
    /// The input of set_rcs: the RCS group state, a translation to start, and whether to stop the translation. A JSON null counts as
    /// an input not given, also inside translation. stop_translation false is an input given that changes nothing.
    /// </summary>
    internal sealed class TranslationRequest
    {
        private TranslationRequest(bool? turnsOn, TranslationInput translation, bool stopGiven, bool stop)
        {
            TurnsOn = turnsOn;
            Translation = translation;
            StopGiven = stopGiven;
            Stop = stop;
        }

        /// <summary>True for state "on", false for "off", null when state was not given.</summary>
        public bool? TurnsOn { get; }

        /// <summary>The translation to start; null when none was given.</summary>
        public TranslationInput Translation { get; }

        /// <summary>Whether stop_translation was given (false counts as given).</summary>
        public bool StopGiven { get; }

        /// <summary>The value of stop_translation; false when it was not given.</summary>
        public bool Stop { get; }

        public static TranslationRequest Read(Dictionary<string, object> args)
        {
            bool? turnsOn = ReadState(args);
            TranslationInput translation = ReadTranslation(args);
            bool stopGiven = args.TryGetValue("stop_translation", out object rawStop) && rawStop != null;
            bool stop = false;
            if (stopGiven)
                stop = rawStop is bool value ? value : throw BridgeException.BadRequest("'stop_translation' must be a boolean");

            if (turnsOn == null && translation == null && !stopGiven)
                throw BridgeException.BadRequest("give at least one of 'state', 'translation' and 'stop_translation'");
            if (turnsOn == false && translation != null)
                throw BridgeException.BadRequest("'translation' cannot be given with state \"off\"");
            if (stop && translation != null)
                throw BridgeException.BadRequest("'translation' cannot be given with 'stop_translation' true");
            return new TranslationRequest(turnsOn, translation, stopGiven, stop);
        }

        private static bool? ReadState(Dictionary<string, object> args)
        {
            string state = args.Str("state");
            if (state == null)
                return null;
            switch (state)
            {
                case "on":
                    return true;
                case "off":
                    return false;
                default:
                    throw BridgeException.BadRequest("'state' must be \"on\" or \"off\"");
            }
        }

        private static TranslationInput ReadTranslation(Dictionary<string, object> args)
        {
            Dictionary<string, object> map = args.Obj("translation");
            if (map == null)
                return null;

            double x = ReadAxis(map, "x");
            double y = ReadAxis(map, "y");
            double z = ReadAxis(map, "z");
            double duration = map.Num("duration_s", required: true).Value;
            if (!IsFinite(duration) || !(duration > 0))
                throw BridgeException.BadRequest("'translation.duration_s' must be a finite number greater than 0");
            if (x == 0 && y == 0 && z == 0)
                throw BridgeException.BadRequest("'translation' needs at least one of x, y, z that is not 0 (use stop_translation to stop)");
            return new TranslationInput(x, y, z, duration);
        }

        private static double ReadAxis(Dictionary<string, object> map, string key)
        {
            double value = map.Num(key) ?? 0;
            if (!IsFinite(value) || value < -1 || value > 1)
                throw BridgeException.BadRequest("'translation." + key + "' must be a number from -1 to 1");
            return value;
        }

        private static bool IsFinite(double value) => !double.IsNaN(value) && !double.IsInfinity(value);
    }
}
