using MegaCrit.Sts2.Core.Commands;
using MegaCrit.Sts2.Core.Entities.Players;
using MegaCrit.Sts2.Core.Entities.Powers;
using MegaCrit.Sts2.Core.GameActions.Multiplayer;
using MegaCrit.Sts2.Core.ValueProps;

namespace BoilerplateMod.Content.Powers;

/// <summary>
/// Example buff: at the start of the owner's turn, gain Block equal to the stack count.
/// Demonstrates a stacking counter power reacting to a turn hook. Powers receive hooks automatically
/// while applied; no subscription is needed.
/// Localization keys: <c>BOILERPLATEMOD-CALIBRATED_POWER.title</c> / <c>.description</c> / <c>.smartDescription</c> in <c>powers.json</c>.
/// </summary>
public sealed class CalibratedPower : BoilerplatePower
{
    public override PowerType Type => PowerType.Buff;

    /// <summary>Counter: re-applying adds to the amount and the number is shown on the icon.</summary>
    public override PowerStackType StackType => PowerStackType.Counter;

    public override async Task AfterPlayerTurnStart(PlayerChoiceContext choiceContext, Player player)
    {
        if (player.Creature != Owner)
        {
            return;
        }

        if (ModConfig.VerboseHookLogging)
        {
            ModEntry.Logger.Info($"{nameof(CalibratedPower)}.{nameof(AfterPlayerTurnStart)}: granting {Amount} Block");
        }

        Flash();
        await CreatureCmd.GainBlock(Owner, Amount, ValueProp.Unpowered, cardPlay: null);
    }
}
