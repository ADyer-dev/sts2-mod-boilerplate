using BaseLib.Config;

namespace BoilerplateMod;

/// <summary>
/// Player-facing settings, shown under Settings → Mod Settings → Boilerplate Mod.
/// BaseLib persists the values to <c>%APPDATA%/SlayTheSpire2/mod_configs/BoilerplateMod.cfg</c>
/// and builds the UI from the public static properties: bool → checkbox, int/float → slider,
/// enum → dropdown, string → text field. Labels come from <c>localization/eng/settings_ui.json</c>
/// using the key <c>BOILERPLATEMOD-&lt;PROPERTY_SLUG&gt;.title</c>.
/// </summary>
internal sealed class ModConfig : SimpleModConfig
{
    /// <summary>Master switch for the run rule in <see cref="Content.Rules.RestSiteBonusRule"/>.</summary>
    public static bool EnableRestSiteBonus { get; set; } = true;

    /// <summary>Extra HP restored when resting; applied only while <see cref="EnableRestSiteBonus"/> is on.</summary>
    [ConfigSlider(0, 30, 1, Format = "{0} HP")]
    public static int RestSiteHealBonus { get; set; } = 5;

    /// <summary>Emits one log line per hook invocation from the example content. Useful when tracing hook order.</summary>
    public static bool VerboseHookLogging { get; set; } = false;
}
