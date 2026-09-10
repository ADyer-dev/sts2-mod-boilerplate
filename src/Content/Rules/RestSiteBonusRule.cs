using BaseLib.Abstracts;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.Rooms;

namespace BoilerplateMod.Content.Rules;

/// <summary>
/// Example run rule: a hidden, always-present model that receives run-scoped hooks without being a card,
/// relic or power. Use this pattern for global mechanics and tracking. BaseLib instantiates it once
/// and subscribes it to run hooks through <c>ModHelper.SubscribeForRunStateHooks</c>.
/// Demonstrates a modifier hook (returns a changed value) and a notification hook (returns a Task).
/// </summary>
public sealed class RestSiteBonusRule() : CustomSingletonModel(HookType.Run)
{
    /// <summary>Adds the configured bonus to every rest site heal. Modifier hooks must stay additive so other mods compose.</summary>
    public override decimal ModifyRestSiteHealAmount(Creature creature, decimal amount)
    {
        if (!ModConfig.EnableRestSiteBonus)
        {
            return amount;
        }

        return amount + ModConfig.RestSiteHealBonus;
    }

    public override Task AfterCombatVictory(CombatRoom room)
    {
        if (ModConfig.VerboseHookLogging)
        {
            ModEntry.Logger.Info($"{nameof(RestSiteBonusRule)}.{nameof(AfterCombatVictory)}: {room.GetType().Name}");
        }

        return Task.CompletedTask;
    }
}
