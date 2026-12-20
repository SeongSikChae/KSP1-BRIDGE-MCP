using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Parts
{
    /// <summary>Walks the module numbers of a part and keeps the parachute modules, each under its module number.</summary>
    public static class ParachuteScan
    {
        /// <summary>The facts <paramref name="at"/> gives for module numbers 0..moduleCount-1, in ascending module number; numbers where it gives nothing are left out.</summary>
        public static List<ParachuteFact> Collect(int moduleCount, Func<int, ParachuteFact?> at)
        {
            List<ParachuteFact> facts = new List<ParachuteFact>();
            for (int moduleIndex = 0; moduleIndex < moduleCount; moduleIndex++)
            {
                ParachuteFact? fact = at(moduleIndex);
                if (fact.HasValue)
                    facts.Add(fact.Value);
            }
            return facts;
        }
    }
}
