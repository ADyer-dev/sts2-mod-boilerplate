using Godot;

namespace BoilerplateMod.Resources;

/// <summary>
/// Builds <c>res://</c> paths into this mod's packed resources and falls back to a placeholder
/// when a file is missing, so a typo in an art file name logs a warning instead of crashing a run.
/// Layout under <c>BoilerplateMod/images/</c> mirrors the vanilla asset categories:
/// <c>card_portraits/</c> (250x190) and <c>card_portraits/big/</c> (1000x760),
/// <c>relics/</c> (94x94, plus <c>_outline</c>) and <c>relics/big/</c> (256x256),
/// <c>potions/</c> and <c>potions/outline/</c> (256x256),
/// <c>powers/</c> (64x64) and <c>powers/big/</c> (256x256).
/// </summary>
public static class Res
{
    private const string ImagesRoot = $"{ModEntry.ResPath}/images";

    public static string CardPortrait(string assetName) => Resolve($"card_portraits/{assetName}.png", "card_portraits/prototype_slash.png");
    public static string BigCardPortrait(string assetName) => Resolve($"card_portraits/big/{assetName}.png", "card_portraits/big/prototype_slash.png");
    public static string RelicIcon(string assetName) => Resolve($"relics/{assetName}.png", "relics/prototype_compass.png");
    public static string RelicOutline(string assetName) => Resolve($"relics/{assetName}_outline.png", "relics/prototype_compass_outline.png");
    public static string BigRelicIcon(string assetName) => Resolve($"relics/big/{assetName}.png", "relics/big/prototype_compass.png");
    public static string PotionImage(string assetName) => Resolve($"potions/{assetName}.png", "potions/prototype_tonic.png");
    public static string PotionOutline(string assetName) => Resolve($"potions/outline/{assetName}.png", "potions/outline/prototype_tonic.png");
    public static string PowerIcon(string assetName) => Resolve($"powers/{assetName}.png", "powers/calibrated_power.png");
    public static string BigPowerIcon(string assetName) => Resolve($"powers/big/{assetName}.png", "powers/big/calibrated_power.png");

    /// <summary>Any file under <c>images/</c> without a fallback; use for one-off art such as event portraits.</summary>
    public static string Image(string relativePath) => $"{ImagesRoot}/{relativePath}";

    /// <summary>
    /// Returns the requested image when it exists in the mounted .pck, otherwise logs once and returns the fallback.
    /// A missing file usually means the .pck was not re-exported after adding art (run <c>dotnet publish</c>).
    /// </summary>
    private static string Resolve(string relativePath, string fallbackRelativePath)
    {
        var path = Image(relativePath);
        if (ResourceLoader.Exists(path))
        {
            return path;
        }

        ModEntry.Logger.Warn($"Missing image {path}; using placeholder. Re-run `dotnet publish` after adding art.");
        return Image(fallbackRelativePath);
    }
}
