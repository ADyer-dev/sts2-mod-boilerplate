using BaseLib.Abstracts;
using BaseLib.Utils;
using BoilerplateMod.Resources;
using MegaCrit.Sts2.Core.Models.PotionPools;

namespace BoilerplateMod.Content.Potions;

/// <summary>
/// Base class for every potion in this mod. Resolves the bottle image and its outline from
/// <c>images/potions/</c> and places potions in the shared pool (offered to every character).
/// </summary>
[Pool(typeof(SharedPotionPool))]
public abstract class BoilerplatePotion : CustomPotionModel
{
    public override string CustomPackedImagePath => Res.PotionImage(this.AssetName());

    public override string CustomPackedOutlinePath => Res.PotionOutline(this.AssetName());
}
