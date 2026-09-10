using BaseLib.Abstracts;
using BaseLib.Extensions;
using BaseLib.Utils;
using BoilerplateMod.Resources;
using MegaCrit.Sts2.Core.Models.RelicPools;

namespace BoilerplateMod.Content.Relics;

/// <summary>
/// Base class for every relic in this mod. Resolves the small icon, its outline and the large icon
/// from <c>images/relics/</c> and places relics in the shared pool (offered to every character).
/// Override <c>[Pool]</c> on a subclass for a character-specific pool such as <c>IroncladRelicPool</c>.
/// </summary>
[Pool(typeof(SharedRelicPool))]
public abstract class BoilerplateRelic : CustomRelicModel
{
    /// <summary><c>PrototypeCompass</c> becomes <c>prototype_compass</c>, matching the png file stems.</summary>
    protected string AssetName => Id.Entry.RemovePrefix().ToLowerInvariant();

    public override string PackedIconPath => Res.RelicIcon(AssetName);

    protected override string PackedIconOutlinePath => Res.RelicOutline(AssetName);

    protected override string BigIconPath => Res.BigRelicIcon(AssetName);
}
