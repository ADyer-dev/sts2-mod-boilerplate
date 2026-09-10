# 6. API cheat sheet

Names verified by decompiling **Slay the Spire 2 v0.111.0** (`sts2.dll`) and **BaseLib 3.4.5** on 2026-09-09. Signatures can change with any update; when in doubt, decompile ([how](07-debugging.md#reading-the-games-code)).

## Namespaces you will import

| Namespace | Contains |
|---|---|
| `MegaCrit.Sts2.Core.Modding` | `ModInitializerAttribute`, `ModManager`, `ModHelper`, `ModManifest`, `Mod` |
| `MegaCrit.Sts2.Core.Models` | `AbstractModel`, `CardModel`, `RelicModel`, `PotionModel`, `PowerModel`, `EventModel`, `SingletonModel`, `ModelDb` |
| `MegaCrit.Sts2.Core.Models.Cards` / `.Relics` / `.Potions` / `.Powers` / `.Acts` | every vanilla model, e.g. `StrikeIronclad`, `Anchor`, `SwiftPotion`, `StrengthPower`, `Overgrowth` |
| `MegaCrit.Sts2.Core.Models.CardPools` / `.RelicPools` / `.PotionPools` | the pool classes listed below |
| `MegaCrit.Sts2.Core.Commands` | `DamageCmd`, `CreatureCmd`, `CardPileCmd`, `PowerCmd`, `PlayerCmd`, `RelicCmd`, `PotionCmd`, `CardCmd`, `CardSelectCmd`, `RewardsCmd`, `OrbCmd`, `TalkCmd`, `VfxCmd`, `SfxCmd` |
| `MegaCrit.Sts2.Core.Entities.Cards` | `CardType`, `CardRarity`, `TargetType`, `CardKeyword`, `CardTag`, `PileType`, `CardPlay` |
| `MegaCrit.Sts2.Core.Entities.Relics` / `.Potions` / `.Powers` | `RelicRarity`; `PotionRarity`, `PotionUsage`; `PowerType`, `PowerStackType` |
| `MegaCrit.Sts2.Core.Entities.Players` / `.Creatures` | `Player`, `Creature` |
| `MegaCrit.Sts2.Core.Localization.DynamicVars` | `DynamicVar` and the `*Var` classes |
| `MegaCrit.Sts2.Core.Localization` | `LocString` |
| `MegaCrit.Sts2.Core.HoverTips` | `HoverTipFactory`, `IHoverTip`, `StaticHoverTip` |
| `MegaCrit.Sts2.Core.ValueProps` | `ValueProp` |
| `MegaCrit.Sts2.Core.GameActions.Multiplayer` | `PlayerChoiceContext` |
| `MegaCrit.Sts2.Core.Combat` | `CombatState`, `ICombatState`, `CombatSide` |
| `MegaCrit.Sts2.Core.Runs` | `RunState`, `IRunState`, `RunManager` |
| `MegaCrit.Sts2.Core.Rooms` | `AbstractRoom`, `CombatRoom`, `RestSiteRoom` |
| `MegaCrit.Sts2.Core.Events` | `EventOption`, `EventLayoutType` |
| `MegaCrit.Sts2.Core.Logging` | `Logger`, `LogType`, `LogLevel`, static `Log` |
| `MegaCrit.Sts2.Core.Nodes.*` | Godot UI nodes: `NRun`, `NCombatRoom`, `NMainMenu` (`Nodes.Screens.MainMenu`) |
| `BaseLib.Abstracts` | `CustomCardModel`, `CustomRelicModel`, `CustomPotionModel`, `CustomPowerModel`, `CustomEventModel`, `CustomSingletonModel`, `CustomCharacterModel`, `CustomCardPoolModel`, … |
| `BaseLib.Utils` | `PoolAttribute`, `CommonActions`, `ModCredits`, `SpireField`, `GeneratedNodePool` |
| `BaseLib.Utils.Attributes` | `CustomIDAttribute` |
| `BaseLib.Config` | `SimpleModConfig`, `ModConfigRegistry`, `Config*Attribute` |
| `BaseLib.Extensions` | `RemovePrefix()`, `GetPrefix()`, many helpers |
| `HarmonyLib` | `Harmony`, `HarmonyPatch`, `AccessTools` |

## Loader surface

```csharp
[ModInitializer("MethodName")]                 // on one class; the method must be static
ModHelper.AddModelToPool<TPool, TModel>();    // before pools freeze; throws afterwards (BaseLib does this for [Pool] classes)
ModHelper.SubscribeForRunStateHooks(string id, RunHookSubscriptionDelegate del);      // IEnumerable<AbstractModel>(RunState)
ModHelper.SubscribeForCombatStateHooks(string id, CombatHookSubscriptionDelegate del);
ModManager.GetLoadedMods()                    // IEnumerable<Mod>: .manifest, .version, .path, .assemblies, .workshopId
ModManager.IsRunningModded(); ModManager.HasHarmonyPatches();
ModManager.GetModdedLocTables(string language, string file)
ModelDb.Card<T>(); ModelDb.Relic<T>(); ModelDb.Potion<T>(); ModelDb.Power<T>(); ModelDb.Event<T>(); ModelDb.Act<T>()
ModelDb.AllCards; ModelDb.AllRelics; ModelDb.AllPotions; ModelDb.AllPowers; ModelDb.AllSharedEvents
ModelDb.GetId(Type); ModelDb.GetEntry(Type)   // slug rules: "PrototypeSlash" -> "PROTOTYPE_SLASH"
```

Manifest fields: `id`, `name`, `author`, `description`, `version`, `has_pck`, `has_dll`, `dependencies[{id,min_version}]`, `affects_gameplay`, `min_game_version`.

## Model base classes

### CardModel

```csharp
protected CardModel(int canonicalEnergyCost, CardType type, CardRarity rarity, TargetType targetType, bool shouldShowInCardLibrary = true)
// BaseLib: CustomCardModel(int baseCost, CardType type, CardRarity rarity, TargetType target, bool showInCardLibrary = true, bool autoAdd = true)
protected override IEnumerable<DynamicVar> CanonicalVars
protected override HashSet<CardTag> CanonicalTags
public    override IEnumerable<CardKeyword> CanonicalKeywords
protected override IEnumerable<IHoverTip> ExtraHoverTips
protected override Task OnPlay(PlayerChoiceContext choiceContext, CardPlay cardPlay)
protected override void OnUpgrade()
public    override Task OnEnqueuePlayVfx(Creature? target)
protected override Task OnTurnEndInHand(PlayerChoiceContext choiceContext)   // with HasTurnEndInHandEffect
public    override string PortraitPath / BetaPortraitPath                        // BaseLib adds CustomPortraitPath (big art), CustomFrame, CustomBannerMaterialPath
public    override bool GainsBlock; CanBeGeneratedInCombat; int MaxUpgradeLevel
// members: Owner (Player), DynamicVars (Damage, Block, Cards, ... or ["Name"]), Id.Entry, IsUpgraded, RunState, CombatState
```

### RelicModel

```csharp
public    abstract RelicRarity Rarity
protected override IEnumerable<DynamicVar> CanonicalVars
protected override IEnumerable<IHoverTip> ExtraHoverTips
public    override string PackedIconPath; protected override string PackedIconOutlinePath; protected override string BigIconPath
public    override bool IsAllowed(IRunState runState); IsAllowedAtNeow(Player); IsAllowedInShops; IsStackable; HasUponPickupEffect
public    override bool ShowCounter; int DisplayAmount; int MerchantCost
public    override Task AfterObtained(); AfterRemoved()
public    void Flash()
// members: Owner (Player), DynamicVars
```

### PotionModel

```csharp
public    abstract PotionRarity Rarity; PotionUsage Usage; TargetType TargetType
protected override IEnumerable<DynamicVar> CanonicalVars
public    override IEnumerable<IHoverTip> ExtraHoverTips
public    override bool CanBeGeneratedInCombat; PassesCustomUsabilityCheck
protected override Task OnUse(PlayerChoiceContext choiceContext, Creature? target)
protected static void AssertValidForTargetedPotion(Creature? target)
// BaseLib: CustomPackedImagePath, CustomPackedOutlinePath, CustomLargeImagePath
```

### PowerModel

```csharp
public    abstract PowerType Type; PowerStackType StackType
public    override bool AllowNegative; ShouldScaleInMultiplayer; int DisplayAmount
protected override IEnumerable<DynamicVar> CanonicalVars
public    override Task BeforeApplied(Creature target, decimal amount, Creature? applier, CardModel? cardSource)
public    override Task AfterApplied(Creature? applier, CardModel? cardSource); AfterRemoved(Creature oldOwner)
protected override object? InitInternalData()      // private per-instance state, GetInternalData<T>()
protected void Flash()
// members: Owner (Creature), Amount (int), AmountOnTurnStart
// BaseLib: CustomPackedIconPath, CustomBigIconPath
```

### EventModel

```csharp
protected abstract IReadOnlyList<EventOption> GenerateInitialOptions()
protected override IEnumerable<DynamicVar> CanonicalVars
public    override bool IsAllowed(IRunState runState); bool IsShared; EventLayoutType LayoutType
protected void SetEventState(LocString description, IEnumerable<EventOption> options); SetEventFinished(LocString)
protected LocString L10NLookup(string key)
// BaseLib CustomEventModel: ActModel[] Acts; CustomInitialPortraitPath; Option(Func<Task>?, string pageKey = "INITIAL", params IHoverTip[]); LockedOption(string); PageDescription(string)
```

### CustomSingletonModel (BaseLib)

```csharp
public sealed class MyRule() : CustomSingletonModel(HookType.Run)   // or HookType.Combat; never both
```

## Commands (async, awaited inside hooks and OnPlay)

```csharp
DamageCmd.Attack(decimal amount).FromCard(CardModel, CardPlay).Targeting(Creature).WithHitFx("vfx/vfx_attack_slash").Execute(PlayerChoiceContext)
CreatureCmd.GainBlock(Creature creature, BlockVar blockVar, CardPlay? cardPlay, bool fast = false)
CreatureCmd.GainBlock(Creature creature, decimal amount, ValueProp props, CardPlay? cardPlay, bool fast = false)
CreatureCmd.Heal(Creature, decimal)                                  // read the class for overloads
CardPileCmd.Draw(PlayerChoiceContext choiceContext, decimal count, Player player, bool fromHandDraw = false)
CardPileCmd.Draw(PlayerChoiceContext choiceContext, Player player)   // one card
CardPileCmd.Add(CardModel card, PileType pile)                       // e.g. add to Deck
PowerCmd.Apply<T>(PlayerChoiceContext ctx, Creature target, decimal amount, Creature? applier, CardModel? cardSource, bool silent = false)
PowerCmd.Apply<T>(PlayerChoiceContext ctx, IEnumerable<Creature>? targets, decimal amount, Creature? applier, CardModel? cardSource, bool silent = false)
PlayerCmd.GainGold(decimal amount, Player player, bool wasStolenBack = false)
PlayerCmd.LoseGold(decimal amount, Player player, GoldLossType goldLossType = GoldLossType.Lost)
RelicCmd.Obtain(RelicModel relic, Player player)                     // relic = ModelDb.Relic<T>().ToMutable()
TalkCmd.Play(LocString text, Creature speaker, double seconds)
NCombatRoom.Instance?.PlaySplashVfx(Creature target, Color color)
```

BaseLib `CommonActions`: `CardAttack(card, target|cardPlay, ...)`, `CardBlock(card, cardPlay)`, `Draw(card, ctx)`, `Apply<T>(ctx, target, card, ...)`, `ApplySelf<T>(ctx, card, amount)`, `SelectCards(...)`, `GenerateCards(...)`.

## Dynamic variables

| Class | Constructor | Description token |
|---|---|---|
| `DamageVar` | `(decimal, ValueProp)` | `{Damage:diff()}` |
| `BlockVar` | `(decimal, ValueProp)` | `{Block:diff()}` |
| `CardsVar` | `(int)` | `{Cards}` |
| `PowerVar<TPower>` | `(decimal)` | `{TPowerClassName:diff()}` e.g. `{StrengthPower:diff()}`; code: `DynamicVars["StrengthPower"]` |
| `GoldVar` | `(int)` | `{Gold}` |
| `EnergyVar`, `HealVar`, `HpLossVar`, `MaxHpVar`, `StarsVar`, `RepeatVar`, `ExtraDamageVar`, `SummonVar`, `ForgeVar` | see decompile | `{Energy}`, `{Heal}`, … |
| `CalculatedDamageVar`, `CalculatedBlockVar` | BaseLib `MakeCalculatedDamage(...)` helpers | `{CalculatedDamage:diff()}` |
| `StringVar`, `IntVar`, `BoolVar` | `(name, value)` | `{Name}` |

`DynamicVars.Damage.BaseValue`, `.IntValue`, `.UpgradeValueBy(decimal)`; typed accessors exist for Damage, Block, Cards, Gold, Energy; others via `DynamicVars["Name"]`.

## Enums

| Enum | Values |
|---|---|
| `CardType` | None, Attack, Skill, Power, Status, Curse, Quest |
| `CardRarity` | None, Basic, Common, Uncommon, Rare, Ancient, Event, Token, Status, Curse, Quest |
| `TargetType` | None, Self, AnyEnemy, AllEnemies, RandomEnemy, AnyPlayer, AnyAlly, AllAllies, TargetedNoCreature, Osty |
| `CardKeyword` | None, Exhaust, Ethereal, Innate, Unplayable, Retain, Sly, Eternal |
| `CardTag` | None, Strike, Defend, Minion, OstyAttack, Shiv |
| `PileType` | None, Draw, Hand, Discard, Exhaust, Play, Deck |
| `RelicRarity` | None, Starter, Common, Uncommon, Rare, Shop, Event, Ancient |
| `PotionRarity` | None, Common, Uncommon, Rare, Event, Token |
| `PotionUsage` | None, CombatOnly, AnyTime, Automatic |
| `PowerType` | None, Buff, Debuff |
| `PowerStackType` | None, Counter, Single |
| `ValueProp` (flags) | Unblockable = 2, Unpowered = 4, Move = 8, SkipHurtAnim = 16 |
| `StaticHoverTip` | None, Channeling, Evoke, Transform, Block, Fatal, Energy, Stun, CardReward, Forge, SummonDynamic, SummonStatic, ReplayDynamic, ReplayStatic, Cook |
| `CombatSide` | None, Player, Enemy |
| `EventLayoutType` | Default, Combat, Ancient, Custom |
| `LogLevel` | VeryDebug, Load, Debug, Info, Warn, Error |

## Pools

| Kind | Classes |
|---|---|
| card | `ColorlessCardPool`, `IroncladCardPool`, `SilentCardPool`, `DefectCardPool`, `NecrobinderCardPool`, `RegentCardPool`, `CurseCardPool`, `StatusCardPool`, `TokenCardPool`, `EventCardPool`, `QuestCardPool`, `DeprivedCardPool` |
| relic | `SharedRelicPool`, `IroncladRelicPool`, `SilentRelicPool`, `DefectRelicPool`, `NecrobinderRelicPool`, `RegentRelicPool`, `EventRelicPool`, `FallbackRelicPool` |
| potion | `SharedPotionPool`, `IroncladPotionPool`, `SilentPotionPool`, `DefectPotionPool`, `NecrobinderPotionPool`, `RegentPotionPool`, `EventPotionPool`, `TokenPotionPool` |

Custom pools for a character: BaseLib `CustomCardPoolModel`, `CustomRelicPoolModel`, `CustomPotionPoolModel`.

## Localization tokens

`{Var:diff()}` upgrade-aware · `{Var}` plain · `{Var:plural:one|many}` · `{Var:cond:<0?A|B}` · `{Var:abs()}` · `{OnPlayer:you|other}` · `[gold] [blue] [red] [green]` colors · `\n` newline. Tables: `cards`, `relics`, `potions`, `powers`, `events`, `card_keywords`, `static_hover_tips`, `settings_ui`, `characters`, `ancients`. Language codes shipped by the game: `deu eng esp fra ind ita jpn kor pol ptb rus spa tha tur zhs zht`.

## Hooks

Every hook below is a `public virtual` member of `AbstractModel`, so any card, relic, power, potion, event or singleton can override it. Notification hooks return `Task` (return `Task.CompletedTask` when synchronous), veto hooks return `bool`, modifier hooks return the adjusted value, `TryModify*` hooks return `true` and set an `out` value. `Early`/`Late` variants order multiple listeners. 182 hooks in v0.111.0.

### Combat lifecycle

| Signature |
|---|
| `Task AfterCombatEnd(CombatRoom room)` |
| `Task AfterCombatVictory(CombatRoom room)` |
| `Task AfterCombatVictoryEarly(CombatRoom room)` |
| `Task AfterCreatureAddedToCombat(Creature creature)` |
| `Task BeforeCombatRewardOffered(RewardsSet rewards, CombatRoom room)` |
| `Task BeforeCombatStart()` |
| `Task BeforeCombatStartLate()` |
| `bool ShouldStopCombatFromEnding()` |

### Turn flow, energy, hand

| Signature |
|---|
| `Task AfterAutoPostPlayPhaseEntered(PlayerChoiceContext choiceContext, Player player)` |
| `Task AfterAutoPrePlayPhaseEntered(PlayerChoiceContext choiceContext, Player player)` |
| `Task AfterAutoPrePlayPhaseEnteredEarly(PlayerChoiceContext choiceContext, Player player)` |
| `Task AfterAutoPrePlayPhaseEnteredLate(PlayerChoiceContext choiceContext, Player player)` |
| `Task AfterCardDrawn(PlayerChoiceContext choiceContext, CardModel card, bool fromHandDraw)` |
| `Task AfterCardDrawnEarly(PlayerChoiceContext choiceContext, CardModel card, bool fromHandDraw)` |
| `Task AfterEnergyReset(Player player)` |
| `Task AfterEnergyResetLate(Player player)` |
| `Task AfterEnergySpent(CardModel card, int amount)` |
| `Task AfterFlush(PlayerChoiceContext choiceContext, Player player, IReadOnlyCollection<CardModel> flushedCards, IReadOnlyCollection<CardModel> retainedCards)` |
| `Task AfterHandEmptied(PlayerChoiceContext choiceContext, Player player)` |
| `Task AfterModifyingEnergyGain()` |
| `Task AfterModifyingHandDraw()` |
| `Task AfterPlayerTurnStart(PlayerChoiceContext choiceContext, Player player)` |
| `Task AfterPlayerTurnStartEarly(PlayerChoiceContext choiceContext, Player player)` |
| `Task AfterPlayerTurnStartLate(PlayerChoiceContext choiceContext, Player player)` |
| `Task AfterPreventingDraw()` |
| `Task AfterShuffle(PlayerChoiceContext choiceContext, Player shuffler)` |
| `Task AfterSideTurnEnd(PlayerChoiceContext choiceContext, CombatSide side, IEnumerable<Creature> participants)` |
| `Task AfterSideTurnEndLate(PlayerChoiceContext choiceContext, CombatSide side, IEnumerable<Creature> participants)` |
| `Task AfterSideTurnStart(CombatSide side, IReadOnlyList<Creature> participants, ICombatState combatState)` |
| `Task AfterSideTurnStartLate(CombatSide side, IReadOnlyList<Creature> participants, ICombatState combatState)` |
| `Task AfterTakingExtraTurn(Player player)` |
| `Task BeforeFlush(PlayerChoiceContext choiceContext, Player player)` |
| `Task BeforeFlushLate(PlayerChoiceContext choiceContext, Player player)` |
| `Task BeforeHandDraw(Player player, PlayerChoiceContext choiceContext, ICombatState combatState)` |
| `Task BeforeHandDrawLate(Player player, PlayerChoiceContext choiceContext, ICombatState combatState)` |
| `Task BeforeSideTurnEnd(PlayerChoiceContext choiceContext, CombatSide side, IEnumerable<Creature> participants)` |
| `Task BeforeSideTurnEndEarly(PlayerChoiceContext choiceContext, CombatSide side, IEnumerable<Creature> participants)` |
| `Task BeforeSideTurnEndVeryEarly(PlayerChoiceContext choiceContext, CombatSide side, IEnumerable<Creature> participants)` |
| `Task BeforeSideTurnStart(PlayerChoiceContext choiceContext, CombatSide side, IReadOnlyList<Creature> participants, ICombatState combatState)` |
| `decimal ModifyEnergyGain(Player player, decimal amount)` |
| `decimal ModifyHandDraw(Player player, decimal count)` |
| `decimal ModifyHandDrawLate(Player player, decimal count)` |
| `decimal ModifyMaxEnergy(Player player, decimal amount)` |
| `void ModifyShuffleOrder(Player player, List<CardModel> cards, bool isInitialShuffle)` |
| `bool ShouldDraw(Player player, bool fromHandDraw)` |
| `bool ShouldFlush(Player player)` |
| `bool ShouldTakeExtraTurn(Player player)` |

### Cards

| Signature |
|---|
| `Task AfterAddToDeckPrevented(CardModel card)` |
| `Task AfterBlockGained(Creature creature, decimal amount, ValueProp props, CardModel? cardSource)` |
| `Task AfterCardChangedPiles(CardModel card, PileType oldPileType, AbstractModel? clonedBy)` |
| `Task AfterCardChangedPilesLate(CardModel card, PileType oldPileType, AbstractModel? clonedBy)` |
| `Task AfterCardDiscarded(PlayerChoiceContext choiceContext, CardModel card)` |
| `Task AfterCardEnteredCombat(CardModel card)` |
| `Task AfterCardExhausted(PlayerChoiceContext choiceContext, CardModel card, bool causedByEthereal)` |
| `Task AfterCardGeneratedForCombat(CardModel card, Player? creator)` |
| `Task AfterCardPlayed(PlayerChoiceContext choiceContext, CardPlay cardPlay)` |
| `Task AfterCardPlayedLate(PlayerChoiceContext choiceContext, CardPlay cardPlay)` |
| `Task AfterDamageGiven(PlayerChoiceContext choiceContext, Creature? dealer, DamageResult result, ValueProp props, Creature target, CardModel? cardSource)` |
| `Task AfterDamageReceived(PlayerChoiceContext choiceContext, Creature target, DamageResult result, ValueProp props, Creature? dealer, CardModel? cardSource)` |
| `Task AfterDamageReceivedLate(PlayerChoiceContext choiceContext, Creature target, DamageResult result, ValueProp props, Creature? dealer, CardModel? cardSource)` |
| `Task AfterModifyingBlockAmount(decimal modifiedAmount, CardModel? cardSource, CardPlay? cardPlay)` |
| `Task AfterModifyingCardPlayCount(CardModel card)` |
| `Task AfterModifyingCardPlayResultLocation(CardModel card, CardLocation cardLocation)` |
| `Task AfterModifyingDamageAmount(CardModel? cardSource)` |
| `Task AfterPotionDiscarded(PotionModel potion)` |
| `Task AfterPowerAmountChanged(PlayerChoiceContext choiceContext, PowerModel power, decimal amount, Creature? applier, CardModel? cardSource)` |
| `Task BeforeBlockGained(Creature creature, decimal amount, ValueProp props, CardModel? cardSource)` |
| `Task BeforeCardAutoPlayed(CardModel card, Creature? target, AutoPlayType type)` |
| `Task BeforeCardPlayed(CardPlay cardPlay)` |
| `Task BeforeCardRemoved(CardModel card)` |
| `Task BeforeDamageReceived(PlayerChoiceContext choiceContext, Creature target, decimal amount, ValueProp props, Creature? dealer, CardModel? cardSource)` |
| `Task BeforePowerAmountChanged(PowerModel power, decimal amount, Creature target, Creature? applier, CardModel? cardSource)` |
| `decimal ModifyBlockAdditive(Creature target, decimal block, ValueProp props, CardModel? cardSource, CardPlay? cardPlay)` |
| `decimal ModifyBlockMultiplicative(Creature target, decimal block, ValueProp props, CardModel? cardSource, CardPlay? cardPlay)` |
| `int ModifyCardPlayCount(CardModel card, Creature? target, int playCount)` |
| `CardLocation ModifyCardPlayResultLocation(CardModel card, bool isAutoPlay, ResourceInfo resources, CardLocation cardLocation)` |
| `CardCreationOptions ModifyCardRewardCreationOptions(Player player, CardCreationOptions options)` |
| `CardCreationOptions ModifyCardRewardCreationOptionsLate(Player player, CardCreationOptions options)` |
| `decimal ModifyCardRewardUpgradeOdds(Player player, CardModel card, decimal odds)` |
| `decimal ModifyDamageAdditive(Creature? target, decimal amount, ValueProp props, Creature? dealer, CardModel? cardSource, CardPlay? cardPlay)` |
| `decimal ModifyDamageCap(Creature? target, ValueProp props, Creature? dealer, CardModel? cardSource, CardPlay? cardPlay)` |
| `decimal ModifyDamageMultiplicative(Creature? target, decimal amount, ValueProp props, Creature? dealer, CardModel? cardSource, CardPlay? cardPlay)` |
| `decimal ModifyHpLostAfterOsty(Creature target, decimal amount, ValueProp props, Creature? dealer, CardModel? cardSource)` |
| `decimal ModifyHpLostAfterOstyLate(Creature target, decimal amount, ValueProp props, Creature? dealer, CardModel? cardSource)` |
| `decimal ModifyHpLostBeforeOsty(Creature target, decimal amount, ValueProp props, Creature? dealer, CardModel? cardSource)` |
| `decimal ModifyHpLostBeforeOstyLate(Creature target, decimal amount, ValueProp props, Creature? dealer, CardModel? cardSource)` |
| `void ModifyMerchantCardCreationResults(Player player, List<CardCreationResult> cards)` |
| `IEnumerable<CardModel> ModifyMerchantCardPool(Player player, IEnumerable<CardModel> options)` |
| `CardRarity ModifyMerchantCardRarity(Player player, CardRarity rarity)` |
| `decimal ModifyPowerAmountGivenAdditive(PowerModel power, Creature giver, decimal amount, Creature? target, CardModel? cardSource)` |
| `decimal ModifyPowerAmountGivenMultiplicative(PowerModel power, Creature giver, decimal amount, Creature? target, CardModel? cardSource)` |
| `int ModifyXValue(CardModel card, int originalValue)` |
| `bool ShouldAddToDeck(CardModel card)` |
| `bool ShouldAfflict(CardModel card, AfflictionModel affliction)` |
| `bool ShouldAllowMerchantCardRemoval(Player player)` |
| `bool ShouldEtherealTrigger(CardModel card)` |
| `bool ShouldPayExcessEnergyCostWithStars(Player player)` |
| `bool ShouldPlay(CardModel card, AutoPlayType autoPlayType)` |
| `bool ShouldPlayerResetEnergy(Player player)` |
| `bool TryModifyCardBeingAddedToDeck(CardModel card, out CardModel? newCard)` |
| `bool TryModifyCardBeingAddedToDeckLate(CardModel card, out CardModel? newCard)` |
| `bool TryModifyCardRewardOptions(Player player, List<CardCreationResult> cardRewardOptions, CardCreationOptions creationOptions)` |
| `bool TryModifyCardRewardOptionsLate(Player player, List<CardCreationResult> cardRewardOptions, CardCreationOptions creationOptions)` |
| `bool TryModifyEnergyCostInCombat(CardModel card, decimal originalCost, out decimal modifiedCost)` |
| `bool TryModifyEnergyCostInCombatLate(CardModel card, decimal originalCost, out decimal modifiedCost)` |
| `bool TryModifyKeywordsInCombat(CardModel card, ISet<CardKeyword> keywords)` |
| `bool TryModifyStarCost(CardModel card, decimal originalCost, out decimal modifiedCost)` |

### Damage, block, HP, death

| Signature |
|---|
| `Task AfterAttack(PlayerChoiceContext choiceContext, AttackCommand command)` |
| `Task AfterBlockBroken(PlayerChoiceContext choiceContext, Creature target, Creature? breaker)` |
| `Task AfterBlockCleared(Creature creature)` |
| `Task AfterCurrentHpChanged(Creature creature, decimal delta)` |
| `Task AfterDeath(PlayerChoiceContext choiceContext, Creature creature, bool wasRemovalPrevented, float deathAnimLength)` |
| `Task AfterDiedToDoom(PlayerChoiceContext choiceContext, IReadOnlyList<Creature> creatures)` |
| `Task AfterModifyingHpLostAfterOsty()` |
| `Task AfterModifyingHpLostBeforeOsty()` |
| `Task AfterOstyRevived(Creature osty)` |
| `Task AfterPreventingBlockClear(AbstractModel preventer, Creature creature)` |
| `Task AfterPreventingDeath(Creature creature)` |
| `Task AfterTargetingBlockedVfx(Creature blocker)` |
| `Task BeforeAttack(AttackCommand command)` |
| `Task BeforeDeath(Creature creature)` |
| `int ModifyAttackHitCount(AttackCommand attack, int hitCount)` |
| `Creature ModifyUnblockedDamageTarget(Creature target, decimal amount, ValueProp props, Creature? dealer)` |
| `bool ShouldAllowHitting(Creature creature)` |
| `bool ShouldAllowTargeting(Creature target)` |
| `bool ShouldClearBlock(Creature creature)` |
| `bool ShouldCreatureBeRemovedFromCombatAfterDeath(Creature creature)` |
| `bool ShouldDie(Creature creature)` |
| `bool ShouldDieLate(Creature creature)` |
| `bool ShouldPowerBeRemovedOnDeath(PowerModel power)` |

### Powers

| Signature |
|---|
| `Task AfterModifyingPowerAmountGiven(PowerModel power)` |
| `Task AfterModifyingPowerAmountReceived(PowerModel power)` |
| `bool TryModifyPowerAmountReceived(PowerModel canonicalPower, Creature target, decimal amount, Creature? applier, out decimal modifiedAmount)` |

### Potions

| Signature |
|---|
| `Task AfterPotionProcured(PotionModel potion)` |
| `Task AfterPotionUsed(PotionModel potion, Creature? target)` |
| `Task BeforePotionUsed(PotionModel potion, Creature? target)` |
| `bool ShouldForcePotionReward(Player player, RoomType roomType)` |
| `bool ShouldProcurePotion(PotionModel potion, Player player)` |

### Gold, stars, rewards, merchant, rest site, treasure

| Signature |
|---|
| `Task AfterGoldGained(Player player)` |
| `Task AfterItemPurchased(Player player, MerchantEntry itemPurchased, int goldSpent)` |
| `Task AfterModifyingCardRewardOptions()` |
| `Task AfterModifyingGoldGained(Player player, decimal amount)` |
| `Task AfterModifyingRewards()` |
| `Task AfterRestSiteHeal(Player player, bool isMimicked)` |
| `Task AfterRestSiteSmith(Player player)` |
| `Task AfterRewardTaken(Player player, Reward reward)` |
| `Task AfterStarsGained(int amount, Player gainer)` |
| `Task AfterStarsSpent(int amount, Player spender)` |
| `IReadOnlyList<LocString> ModifyExtraRestSiteHealText(Player player, IReadOnlyList<LocString> currentExtraText)` |
| `decimal ModifyGoldGained(Player player, decimal amount)` |
| `decimal ModifyMerchantPrice(Player player, MerchantEntry entry, decimal cost)` |
| `decimal ModifyRestSiteHealAmount(Creature creature, decimal amount)` |
| `bool ShouldAllowSelectingMoreCardRewards(Player player, CardReward cardReward)` |
| `bool ShouldDisableRemainingRestSiteOptions(Player player)` |
| `bool ShouldGainStars(decimal amount, Player player)` |
| `bool ShouldGenerateTreasure(Player player)` |
| `bool ShouldRefillMerchantEntry(MerchantEntry entry, Player player)` |
| `bool TryModifyCardRewardAlternatives(Player player, CardReward cardReward, List<CardRewardAlternative> alternatives)` |
| `bool TryModifyRestSiteHealRewards(Player player, List<Reward> rewards, bool isMimicked)` |
| `bool TryModifyRestSiteOptions(Player player, ICollection<RestSiteOption> options)` |
| `bool TryModifyRewards(Player player, List<Reward> rewards, AbstractRoom? room)` |
| `bool TryModifyRewardsLate(Player player, List<Reward> rewards, AbstractRoom? room)` |

### Run, map, rooms, events, ancients

| Signature |
|---|
| `Task AfterActEntered()` |
| `Task AfterForge(decimal amount, Player forger, AbstractModel? source)` |
| `Task AfterMapGenerated(ActMap map, int actIndex)` |
| `Task AfterModifyingOrbPassiveTriggerCount(OrbModel orb)` |
| `Task AfterOrbChanneled(PlayerChoiceContext choiceContext, Player player, OrbModel orb)` |
| `Task AfterOrbEvoked(PlayerChoiceContext choiceContext, OrbModel orb, IEnumerable<Creature> targets)` |
| `Task AfterRoomEntered(AbstractRoom room)` |
| `Task AfterSummon(PlayerChoiceContext choiceContext, Player summoner, decimal amount)` |
| `Task BeforeRoomEntered(AbstractRoom room)` |
| `ActMap ModifyGeneratedMap(IRunState runState, ActMap map, int actIndex)` |
| `ActMap ModifyGeneratedMapLate(IRunState runState, ActMap map, int actIndex)` |
| `EventModel ModifyNextEvent(EventModel currentEvent)` |
| `float ModifyOddsIncreaseForUnrolledRoomType(RoomType roomType, float oddsIncrease)` |
| `int ModifyOrbPassiveTriggerCounts(OrbModel orb, int triggerCount)` |
| `decimal ModifyOrbValue(OrbModel orb, decimal value)` |
| `decimal ModifySummonAmount(Player summoner, decimal amount, AbstractModel? source)` |
| `IReadOnlySet<RoomType> ModifyUnknownMapPointRoomTypes(IReadOnlySet<RoomType> roomTypes)` |
| `bool ShouldAllowAncient(Player player, AncientEventModel ancient)` |
| `bool ShouldAllowFreeTravel()` |
| `bool ShouldProceedToNextMapPoint()` |


Next: [Debugging](07-debugging.md)
