using MegaCrit.Sts2.Core.Commands;
using MegaCrit.Sts2.Core.Entities.Relics;
using MegaCrit.Sts2.Core.HoverTips;
using MegaCrit.Sts2.Core.Localization.DynamicVars;
using MegaCrit.Sts2.Core.ValueProps;

namespace BoilerplateMod.Content.Relics;

/// <summary>
/// Example relic: start each combat with Block. Demonstrates a combat lifecycle hook,
/// an unpowered Block variable (not modified by Dexterity or Frail) and a static hover tip.
/// Localization keys: <c>BOILERPLATEMOD-PROTOTYPE_COMPASS.title</c> / <c>.description</c> / <c>.flavor</c> in <c>relics.json</c>.
/// </summary>
public sealed class PrototypeCompass : BoilerplateRelic
{
    public override RelicRarity Rarity => RelicRarity.Common;

    protected override IEnumerable<DynamicVar> CanonicalVars => [new BlockVar(6m, ValueProp.Unpowered)];

    /// <summary>Extra tooltips shown when hovering the relic; here the keyword explanation for Block.</summary>
    protected override IEnumerable<IHoverTip> ExtraHoverTips => [HoverTipFactory.Static(StaticHoverTip.Block)];

    public override async Task BeforeCombatStart()
    {
        if (ModConfig.VerboseHookLogging)
        {
            ModEntry.Logger.Info($"{nameof(PrototypeCompass)}.{nameof(BeforeCombatStart)}");
        }

        Flash();
        await CreatureCmd.GainBlock(Owner.Creature, DynamicVars.Block, cardPlay: null);
    }
}
