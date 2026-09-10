using HarmonyLib;
using MegaCrit.Sts2.Core.Modding;
using MegaCrit.Sts2.Core.Nodes.Screens.MainMenu;

namespace BoilerplateMod.Patches;

/// <summary>
/// Example Harmony patch: runs after the main menu finishes loading and logs the active mod list.
/// Harmony is the tool of last resort, for behavior no model override or hook can reach.
/// Keep patches narrow (one exact method), prefer Postfix over Prefix, and never block on async targets.
/// Re-verify the target signature after every game update; a patch can bind yet run at the wrong moment.
/// </summary>
[HarmonyPatch(typeof(NMainMenu), nameof(NMainMenu._Ready))]
internal static class MainMenuReadyPatch
{
    private static void Postfix()
    {
        var loadedMods = ModManager.GetLoadedMods()
            .Select(mod => mod.manifest?.id ?? "<unknown>")
            .OrderBy(id => id, StringComparer.Ordinal);

        ModEntry.Logger.Info($"Main menu ready. Loaded mods: {string.Join(", ", loadedMods)}");
    }
}
