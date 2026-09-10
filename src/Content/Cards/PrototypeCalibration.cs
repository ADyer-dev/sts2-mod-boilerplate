using BoilerplateMod.Content.Powers;
using MegaCrit.Sts2.Core.Commands;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.GameActions.Multiplayer;
using MegaCrit.Sts2.Core.HoverTips;
using MegaCrit.Sts2.Core.Localization.DynamicVars;
using MegaCrit.Sts2.Core.ValueProps;

namespace BoilerplateMod.Content.Cards;

/// <summary>
/// Example skill: gain Block and apply the mod's own power to yourself. Demonstrates two variables,
/// a power variable keyed by the power's class name, a hover tip for the applied power,
/// and the vanilla <c>PowerCmd</c> command.
/// Localization keys: <c>BOILERPLATEMOD-PROTOTYPE_CALIBRATION.title</c> / <c>.description</c> in <c>cards.json</c>.
/// </summary>
public sealed class PrototypeCalibration() : BoilerplateCard(1, CardType.Skill, CardRarity.Uncommon, TargetType.Self)
{
    /// <summary>Name under which the power amount is exposed to the description as <c>{CalibratedPower:diff()}</c>.</summary>
    private const string PowerVarName = nameof(CalibratedPower);

    protected override IEnumerable<DynamicVar> CanonicalVars =>
    [
        new BlockVar(5m, ValueProp.Move),
        new PowerVar<CalibratedPower>(2m),
    ];

    protected override IEnumerable<IHoverTip> ExtraHoverTips => [HoverTipFactory.FromPower<CalibratedPower>()];

    protected override async Task OnPlay(PlayerChoiceContext choiceContext, CardPlay cardPlay)
    {
        await CreatureCmd.GainBlock(Owner.Creature, DynamicVars.Block, cardPlay);
        await PowerCmd.Apply<CalibratedPower>(choiceContext, Owner.Creature, DynamicVars[PowerVarName].BaseValue, Owner.Creature, this);
    }

    protected override void OnUpgrade()
    {
        DynamicVars.Block.UpgradeValueBy(3m);
        DynamicVars[PowerVarName].UpgradeValueBy(1m);
    }
}
