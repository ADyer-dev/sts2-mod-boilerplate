using System.Reflection;
using BaseLib.Config;
using HarmonyLib;
using MegaCrit.Sts2.Core.Logging;
using MegaCrit.Sts2.Core.Modding;
using Logger = MegaCrit.Sts2.Core.Logging.Logger;

namespace BoilerplateMod;

/// <summary>
/// Mod entry point. The game's loader locates this class through <see cref="ModInitializerAttribute"/>
/// and calls <see cref="Initialize"/> exactly once, after the .dll and .pck are loaded and before
/// content pools are frozen. Anything that must happen at startup belongs here.
/// </summary>
[ModInitializer(nameof(Initialize))]
public static class ModEntry
{
    /// <summary>
    /// Mod identifier. Must match the manifest <c>id</c>, the resource folder name and the root namespace:
    /// the loader keys everything on the manifest id, and BaseLib derives model id prefixes from the root namespace.
    /// </summary>
    public const string ModId = "BoilerplateMod";

    /// <summary>Root of this mod's packed resources, as mounted by the loader from the .pck.</summary>
    public const string ResPath = $"res://{ModId}";

    /// <summary>Shared logger. Output is prefixed with the mod id in the game log.</summary>
    public static Logger Logger { get; } = new(ModId, LogType.Generic);

    /// <summary>Single Harmony instance for the mod so every patch can be listed or unpatched together.</summary>
    public static Harmony Harmony { get; } = new(ModId);

    /// <summary>
    /// Startup sequence. Order matters: config is registered first so content can read it,
    /// then Harmony patches are applied. Content models need no explicit registration;
    /// BaseLib discovers every <c>Custom*Model</c> subclass carrying a <c>[Pool]</c> attribute.
    /// </summary>
    public static void Initialize()
    {
        Logger.Info($"Initializing {ModId} v{typeof(ModEntry).Assembly.GetName().Version}");

        ModConfigRegistry.Register(ModId, new ModConfig());

        Harmony.PatchAll(Assembly.GetExecutingAssembly());

        Logger.Info($"{ModId} initialized with {Harmony.GetPatchedMethods().Count()} patched method(s)");
    }
}
