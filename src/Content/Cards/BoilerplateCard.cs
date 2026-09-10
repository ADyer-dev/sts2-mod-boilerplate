using BaseLib.Abstracts;
using BaseLib.Utils;
using BoilerplateMod.Resources;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Models.CardPools;

namespace BoilerplateMod.Content.Cards;

/// <summary>
/// Base class for every card in this mod. Resolves portrait art from <c>images/card_portraits/</c>
/// by the card's asset name and places cards in the colorless pool by default. Override the
/// <c>[Pool]</c> attribute on a subclass to target a character pool such as <c>IroncladCardPool</c>.
/// </summary>
/// <param name="cost">Energy cost; use <c>-1</c> for X-cost cards.</param>
/// <param name="type">Attack, Skill, Power, Status or Curse.</param>
/// <param name="rarity">Drives reward and shop frequency.</param>
/// <param name="target">Who the card can be played on; determines whether a target must be chosen.</param>
[Pool(typeof(ColorlessCardPool))]
public abstract class BoilerplateCard(int cost, CardType type, CardRarity rarity, TargetType target)
    : CustomCardModel(cost, type, rarity, target)
{
    public override string CustomPortraitPath => Res.BigCardPortrait(this.AssetName());

    public override string PortraitPath => Res.CardPortrait(this.AssetName());

    /// <summary>Beta art variant shown when the player enables it; the boilerplate ships no separate beta art.</summary>
    public override string BetaPortraitPath => PortraitPath;
}
