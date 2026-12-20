using System;

namespace KspBridge.Mod.Core
{
    /// <summary>
    /// Read access to "is a free RCS translation running at this UT". One instance per logic generation is shared by the Coordinator
    /// (which refuses plans while a translation runs and cleans up one that has ended) and every module; the control module is the
    /// only one that supplies the answer, by calling <see cref="Provide"/> once at registration.
    /// </summary>
    public sealed class TranslationStatus
    {
        private Func<double, bool> source;

        /// <summary>Sets where the answer comes from. The source stops a translation whose end time is not after the given UT before it answers.</summary>
        public void Provide(Func<double, bool> isActiveAt) => source = isActiveAt;

        /// <summary>True when a translation is running at <paramref name="ut"/>; false when none is, or nothing supplies the answer.</summary>
        public bool IsActive(double ut) => source != null && source(ut);
    }
}
