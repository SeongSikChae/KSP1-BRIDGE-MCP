using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Ascent
{
    /// <summary>
    /// The stage that drops each part: the highest stage that cuts the way from the part to the root, at a decoupler or a docking
    /// port that works when staged. The separation stage the game stores on a part holds the cut nearest to it instead, and counts
    /// a docking port with staging off.
    /// </summary>
    internal sealed class StageDrops
    {
        /// <summary>A part cut from its parent, to the highest stage that cuts there.</summary>
        private readonly Dictionary<Part, int> cuts = new Dictionary<Part, int>();

        public StageDrops(IReadOnlyList<Part> parts)
        {
            for (int i = 0; i < parts.Count; i++)
            {
                Part part = parts[i];
                if (part == null)
                    continue;
                PartModuleList modules = part.Modules;
                for (int j = 0; j < modules.Count; j++)
                {
                    // StagingEnabled of both module types: stagingEnabled and staged, without which staging does not cut.
                    if (modules[j] is ModuleDecouplerBase decoupler)
                    {
                        if (!decoupler.StagingEnabled())
                            continue;
                        if (decoupler.isOmniDecoupler)
                            CutAround(part);
                        else
                            CutAtNode(part, decoupler.ExplosiveNode);
                    }
                    else if (modules[j] is ModuleDockingNode port && port.StagingEnabled())
                    {
                        CutAtNode(part, port.referenceNode);
                    }
                }
            }
        }

        /// <summary>The stage that drops <paramref name="part"/>; -1 when it stays with the root.</summary>
        public int Of(Part part)
        {
            int stage = -1;
            for (Part p = part; p != null; p = p.parent)
            {
                if (cuts.TryGetValue(p, out int cut) && cut > stage)
                    stage = cut;
            }
            return stage;
        }

        /// <summary>An omni decoupler cuts every child off, and itself when it has a parent.</summary>
        private void CutAround(Part separator)
        {
            List<Part> children = separator.children;
            for (int i = 0; i < children.Count; i++)
                Cut(children[i], separator.inverseStage);
            if (separator.parent != null)
                Cut(separator, separator.inverseStage);
        }

        /// <summary>The part on the node falls off, or the separator itself when that part is its parent.</summary>
        private void CutAtNode(Part separator, AttachNode node)
        {
            if (node == null || node.attachedPart == null)
                return;
            Cut(node.attachedPart == separator.parent ? separator : node.attachedPart, separator.inverseStage);
        }

        private void Cut(Part part, int stage)
        {
            if (!cuts.TryGetValue(part, out int highest) || stage > highest)
                cuts[part] = stage;
        }
    }
}
