using BaseLib.Abstracts;
using BaseLib.Extensions;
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
    /// <summary><c>PrototypeTonic</c> becomes <c>prototype_tonic</c>, matching the png file stems.</summary>
    protected string AssetName => Id.Entry.RemovePrefix().ToLowerInvariant();

    public override string CustomPackedImagePath => Res.PotionImage(AssetName);

    public override string CustomPackedOutlinePath => Res.PotionOutline(AssetName);
}
