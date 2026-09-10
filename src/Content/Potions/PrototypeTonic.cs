using Godot;
using MegaCrit.Sts2.Core.Commands;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.Entities.Potions;
using MegaCrit.Sts2.Core.GameActions.Multiplayer;
using MegaCrit.Sts2.Core.Localization.DynamicVars;
using MegaCrit.Sts2.Core.Nodes.Rooms;

namespace BoilerplateMod.Content.Potions;

/// <summary>
/// Example potion: draw cards. Demonstrates a combat-only, player-targeted potion and the
/// multiplayer-safe pattern of acting on <c>target.Player</c> rather than a local singleton.
/// Localization keys: <c>BOILERPLATEMOD-PROTOTYPE_TONIC.title</c> / <c>.description</c> in <c>potions.json</c>.
/// </summary>
public sealed class PrototypeTonic : BoilerplatePotion
{
    public override PotionRarity Rarity => PotionRarity.Common;

    public override PotionUsage Usage => PotionUsage.CombatOnly;

    /// <summary>AnyPlayer lets co-op players throw the potion to each other; Self restricts it to the owner.</summary>
    public override TargetType TargetType => TargetType.AnyPlayer;

    protected override IEnumerable<DynamicVar> CanonicalVars => [new CardsVar(2)];

    protected override async Task OnUse(PlayerChoiceContext choiceContext, Creature? target)
    {
        AssertValidForTargetedPotion(target);
        var player = target.Player ?? throw new InvalidOperationException($"{nameof(PrototypeTonic)} was used on a non-player creature.");

        NCombatRoom.Instance?.PlaySplashVfx(target, new Color("7a4c9e"));
        await CardPileCmd.Draw(choiceContext, DynamicVars.Cards.BaseValue, player);
    }
}
