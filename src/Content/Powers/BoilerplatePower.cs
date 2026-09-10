using BaseLib.Abstracts;
using BaseLib.Extensions;
using BoilerplateMod.Resources;

namespace BoilerplateMod.Content.Powers;

/// <summary>
/// Base class for every power (buff or debuff) in this mod. Resolves icons from <c>images/powers/</c>
/// by asset name. Powers are not pooled; they exist as soon as something applies them.
/// </summary>
public abstract class BoilerplatePower : CustomPowerModel
{
    /// <summary><c>CalibratedPower</c> becomes <c>calibrated_power</c>, matching the png file stems.</summary>
    protected string AssetName => Id.Entry.RemovePrefix().ToLowerInvariant();

    public override string CustomPackedIconPath => Res.PowerIcon(AssetName);

    public override string CustomBigIconPath => Res.BigPowerIcon(AssetName);
}
