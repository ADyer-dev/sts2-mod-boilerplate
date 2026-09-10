using BaseLib.Extensions;
using MegaCrit.Sts2.Core.Models;

namespace BoilerplateMod.Resources;

/// <summary>
/// Shared helper used by every <c>Boilerplate*</c> base class so the art file stem convention
/// lives in one place instead of being redeclared identically on each content kind.
/// </summary>
internal static class AbstractModelExtensions
{
    /// <summary>
    /// File stem used for art lookups: the model id without the mod prefix, lower-cased.
    /// <c>PrototypeSlash</c> becomes <c>BOILERPLATEMOD-PROTOTYPE_SLASH</c> and resolves to <c>prototype_slash</c>.
    /// </summary>
    public static string AssetName(this AbstractModel model) => model.Id.Entry.RemovePrefix().ToLowerInvariant();
}
