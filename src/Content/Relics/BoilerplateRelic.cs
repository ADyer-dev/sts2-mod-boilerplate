using BaseLib.Abstracts;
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
    public override string PackedIconPath => Res.RelicIcon(this.AssetName());

    protected override string PackedIconOutlinePath => Res.RelicOutline(this.AssetName());

    protected override string BigIconPath => Res.BigRelicIcon(this.AssetName());
}
