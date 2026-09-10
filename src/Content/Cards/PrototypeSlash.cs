using MegaCrit.Sts2.Core.Commands;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.GameActions.Multiplayer;
using MegaCrit.Sts2.Core.Localization.DynamicVars;
using MegaCrit.Sts2.Core.ValueProps;

namespace BoilerplateMod.Content.Cards;

/// <summary>
/// Example attack: deal damage to one enemy. Demonstrates the damage variable,
/// the attack command builder and an upgrade that scales a variable.
/// Localization keys: <c>BOILERPLATEMOD-PROTOTYPE_SLASH.title</c> / <c>.description</c> in <c>cards.json</c>.
/// </summary>
public sealed class PrototypeSlash() : BoilerplateCard(1, CardType.Attack, CardRarity.Common, TargetType.AnyEnemy)
{
    /// <summary>Base values before powers apply; <c>ValueProp.Move</c> marks the damage as a card attack for Strength and Vulnerable.</summary>
    protected override IEnumerable<DynamicVar> CanonicalVars => [new DamageVar(8m, ValueProp.Move)];

    protected override async Task OnPlay(PlayerChoiceContext choiceContext, CardPlay cardPlay)
    {
        ArgumentNullException.ThrowIfNull(cardPlay.Target);

        await DamageCmd.Attack(DynamicVars.Damage.BaseValue)
            .FromCard(this, cardPlay)
            .Targeting(cardPlay.Target)
            .WithHitFx("vfx/vfx_attack_slash")
            .Execute(choiceContext);
    }

    protected override void OnUpgrade() => DynamicVars.Damage.UpgradeValueBy(3m);
}
