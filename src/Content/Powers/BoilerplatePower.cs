using BaseLib.Abstracts;
using BoilerplateMod.Resources;

namespace BoilerplateMod.Content.Powers;

/// <summary>
/// Base class for every power (buff or debuff) in this mod. Resolves icons from <c>images/powers/</c>
/// by asset name. Powers are not pooled; they exist as soon as something applies them.
/// </summary>
public abstract class BoilerplatePower : CustomPowerModel
{
    public override string CustomPackedIconPath => Res.PowerIcon(this.AssetName());

    public override string CustomBigIconPath => Res.BigPowerIcon(this.AssetName());
}
