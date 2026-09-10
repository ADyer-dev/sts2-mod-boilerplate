# 5. Extending the mod

How to add each kind of content, in the order most mods grow. Every section follows the same recipe:

1. add a class under `src/Content/<Kind>/` that inherits the mod's base class for that kind,
2. add its localization keys to `BoilerplateMod/localization/eng/<table>.json`,
3. drop art with the matching file stem into `BoilerplateMod/images/<kind>/`,
4. `dotnet publish` (assets changed), launch, test, read the log.

Names matter: a class `FrostLance` gets the id `BOILERPLATEMOD-FROST_LANCE`, the localization keys `BOILERPLATEMOD-FROST_LANCE.*`, and the art stem `frost_lance`. See [Project anatomy](03-project-anatomy.md#how-ids-and-localization-keys-are-derived).

Three integration levels exist, and you should use the least invasive one that works:

| Level | Mechanism | Use for |
|---|---|---|
| model override | override `OnPlay`, `OnUse`, `BeforeCombatStart`, ... on your own model | new content |
| semantic hook | override any `AbstractModel` hook on a model you own (relic, power, singleton) | reacting to game events |
| Harmony patch | prefix/postfix a game method | behavior no override or hook reaches |

The full hook list is in the [API cheat sheet](06-api-cheatsheet.md#hooks).

---

## Cards

Inherit `BoilerplateCard`. The constructor sets cost, type, rarity and target; the class body declares variables, play logic and upgrade.

```csharp
public sealed class FrostLance() : BoilerplateCard(2, CardType.Attack, CardRarity.Uncommon, TargetType.AnyEnemy)
{
    protected override IEnumerable<DynamicVar> CanonicalVars =>
    [
        new DamageVar(12m, ValueProp.Move),
        new PowerVar<WeakPower>(1m),            // exposed as {WeakPower} in the description
    ];

    protected override IEnumerable<IHoverTip> ExtraHoverTips => [HoverTipFactory.FromPower<WeakPower>()];

    protected override async Task OnPlay(PlayerChoiceContext choiceContext, CardPlay cardPlay)
    {
        ArgumentNullException.ThrowIfNull(cardPlay.Target);
        await DamageCmd.Attack(DynamicVars.Damage.BaseValue).FromCard(this, cardPlay)
            .Targeting(cardPlay.Target).WithHitFx("vfx/vfx_attack_slash").Execute(choiceContext);
        await PowerCmd.Apply<WeakPower>(choiceContext, cardPlay.Target, DynamicVars[nameof(WeakPower)].BaseValue, Owner.Creature, this);
    }

    protected override void OnUpgrade() => DynamicVars.Damage.UpgradeValueBy(4m);
}
```

```json
"BOILERPLATEMOD-FROST_LANCE.title": "Frost Lance",
"BOILERPLATEMOD-FROST_LANCE.description": "Deal {Damage:diff()} damage.\nApply {WeakPower:diff()} [gold]Weak[/gold]."
```

Common variations:

| Want | Do |
|---|---|
| Skill that gains Block | `new BlockVar(8m, ValueProp.Move)` and `await CreatureCmd.GainBlock(Owner.Creature, DynamicVars.Block, cardPlay);` |
| Draw cards | `new CardsVar(2)` and `await CardPileCmd.Draw(choiceContext, DynamicVars.Cards.BaseValue, Owner);` |
| Hit all enemies | `TargetType.AllEnemies` and target `cardPlay.Target`-less: use `.TargetingAll...` builders or loop `CombatState` enemies; copy a vanilla card such as `Cleave` |
| Multi-hit | `DamageCmd.Attack(...)...WithHitCount(n)` style builders exist; read `TwinStrike` |
| X cost | pass `-1` as cost; read `Whirlwind` for `HasEnergyCostX` and `ModifyXValue` |
| Exhaust / Ethereal / Innate / Retain | `protected override IEnumerable<CardKeyword> CanonicalKeywords => [CardKeyword.Exhaust];` |
| Mark as a Strike or Defend | `protected override HashSet<CardTag> CanonicalTags => [CardTag.Strike];` |
| Power-type card | `CardType.Power`, apply a power to `Owner.Creature` in `OnPlay` (see `Inflame`) |
| Hide from the library | `CustomCardModel` constructor parameter `showInCardLibrary: false` |
| Character pool instead of colorless | put `[Pool(typeof(IroncladCardPool))]` on the card class (attribute on the subclass wins) |

Art: `images/card_portraits/<stem>.png` at 250x190 and `images/card_portraits/big/<stem>.png` at 1000x760. Full-art cards use 606x852 for big art; adjust `Res` if you use them.

Play with the real thing: decompile a vanilla card of the same shape and copy its command chain. `Backflip`, `StrikeIronclad`, `Inflame` and `PerfectedStrike` cover most patterns.

---

## Powers

Inherit `BoilerplatePower`. Set `Type` (Buff/Debuff) and `StackType` (Counter shows a number and stacks; Single is on/off). Override hooks to give it behavior; `Owner` is the `Creature` carrying the power and `Amount` is the stack count.

```csharp
public sealed class ThornsOfIcePower : BoilerplatePower
{
    public override PowerType Type => PowerType.Buff;
    public override PowerStackType StackType => PowerStackType.Counter;

    public override async Task AfterDamageReceived(PlayerChoiceContext choiceContext, Creature target, DamageResult result,
        ValueProp props, Creature? dealer, CardModel? cardSource)
    {
        if (target != Owner || dealer == null || !props.IsPoweredAttack()) return;
        Flash();
        await DamageCmd.Damage(Amount) ... // read ThornsPower for the exact builder
    }
}
```

Modifier powers return values instead: `ModifyDamageAdditive`, `ModifyBlockMultiplicative`, `ModifyHandDraw`, ... (see `StrengthPower`).

Localization in `powers.json`: `.title`, `.description` (static text shown in the compendium) and `.smartDescription` (in-combat text with `{Amount}`, `{OnPlayer:your|[gold]{OwnerName}'s[/gold]}`). Art: `images/powers/<stem>.png` 64x64 and `images/powers/big/<stem>.png` 256x256.

Apply a power from anywhere: `await PowerCmd.Apply<ThornsOfIcePower>(choiceContext, target, amount, applier, cardSource);` or BaseLib's `CommonActions.ApplySelf<T>(choiceContext, card, amount)`.

Powers that expire each turn or have per-turn bookkeeping: read `VigorPower` (uses `InitInternalData` for private state) and BaseLib's `CustomTemporaryPowerModel`.

---

## Relics

Inherit `BoilerplateRelic`. `Rarity` is the only required member. `Owner` is the `Player`.

```csharp
public sealed class LuckyCoin : BoilerplateRelic
{
    public override RelicRarity Rarity => RelicRarity.Uncommon;
    protected override IEnumerable<DynamicVar> CanonicalVars => [new GoldVar(15)];

    public override async Task AfterCombatVictory(CombatRoom room)
    {
        Flash();
        await PlayerCmd.GainGold(DynamicVars.Gold.IntValue, Owner);
    }
}
```

| Want | Do |
|---|---|
| Counter on the icon | `public override bool ShowCounter => true;` and `public override int DisplayAmount => <state>;` |
| Do something on pickup | override `AfterObtained()` (`HasUponPickupEffect => true` for the pickup animation) |
| Restrict when it can appear | `public override bool IsAllowed(IRunState runState)` |
| Keep it out of shops | `IsAllowedInShops => false` |
| Character-specific | `[Pool(typeof(SilentRelicPool))]` on the class; starter relics use `RelicRarity.Starter` |
| Persistent per-run state | BaseLib `SavedSpireField` / automatic `SavedProperty` registration (wiki: SpireField) |

Localization in `relics.json`: `.title`, `.description`, `.flavor`. Art: `images/relics/<stem>.png` and `<stem>_outline.png` at 94x94, `images/relics/big/<stem>.png` at 256x256. Vanilla relics use `[blue]{Block}[/blue]` (no `diff()` because relics do not upgrade).

Grant a relic in code: `await RelicCmd.Obtain(ModelDb.Relic<LuckyCoin>().ToMutable(), player);`. Never insert into collections directly; commands run the hooks and animations.

---

## Potions

Inherit `BoilerplatePotion`. Required: `Rarity`, `Usage` (`CombatOnly`, `AnyTime`, `Automatic`), `TargetType`. Logic goes in `OnUse`; call `AssertValidForTargetedPotion(target)` first for targeted potions.

```csharp
public sealed class FocusFlask : BoilerplatePotion
{
    public override PotionRarity Rarity => PotionRarity.Uncommon;
    public override PotionUsage Usage => PotionUsage.CombatOnly;
    public override TargetType TargetType => TargetType.AnyPlayer;
    protected override IEnumerable<DynamicVar> CanonicalVars => [new PowerVar<StrengthPower>(2m)];

    protected override async Task OnUse(PlayerChoiceContext choiceContext, Creature? target)
    {
        AssertValidForTargetedPotion(target);
        await PowerCmd.Apply<StrengthPower>(choiceContext, target, DynamicVars[nameof(StrengthPower)].BaseValue, target, null);
    }
}
```

`TargetType.AnyPlayer` lets co-op players hand potions around; use `target.Player` rather than assuming a local player. Localization in `potions.json`: `.title`, `.description`. Art: `images/potions/<stem>.png` and `images/potions/outline/<stem>.png` at 256x256.

---

## Events

Events are not pooled by the game; acts pick from their own lists. BaseLib's `CustomEventModel` handles registration: override `Acts` with the acts that should offer the event (empty array means every act via the shared event list).

```csharp
public sealed class WanderingTinker : CustomEventModel
{
    public override ActModel[] Acts => [ModelDb.Act<Overgrowth>()];    // act 1 only
    public override string? CustomInitialPortraitPath => Res.Image("events/wandering_tinker.png");
    protected override IEnumerable<DynamicVar> CanonicalVars => [new GoldVar(40)];

    protected override IReadOnlyList<EventOption> GenerateInitialOptions() =>
    [
        Option(Trade, "TRADE"),          // key under pages.INITIAL.options
        LockedOption("LEAVE"),           // greyed out, no delegate
    ];

    private async Task Trade()
    {
        var player = (Player)Owner!;
        await PlayerCmd.GainGold(DynamicVars.Gold.IntValue, player);
        SetEventFinished(PageDescription("TRADE"));
    }
}
```

```json
"BOILERPLATEMOD-WANDERING_TINKER.title": "Wandering Tinker",
"BOILERPLATEMOD-WANDERING_TINKER.pages.INITIAL.description": "A tinker offers a trade.",
"BOILERPLATEMOD-WANDERING_TINKER.pages.INITIAL.options.TRADE.title": "Trade",
"BOILERPLATEMOD-WANDERING_TINKER.pages.INITIAL.options.TRADE.description": "Gain [gold]{Gold}[/gold] Gold.",
"BOILERPLATEMOD-WANDERING_TINKER.pages.INITIAL.options.LEAVE.title": "Leave",
"BOILERPLATEMOD-WANDERING_TINKER.pages.TRADE.description": "You walk away richer."
```

Put the table in `localization/eng/events.json`. Multi-page events call `SetEventState(description, options)` instead of `SetEventFinished`. `IsAllowed(IRunState)` gates eligibility. Read a vanilla event of similar shape (`ThisOrThat`, `CrystalSphereEvent` for custom layouts) and BaseLib's `CustomEventModel` for the `Option` overloads.

---

## Run rules and hidden trackers

A `CustomSingletonModel` receives hooks without being visible content. The boilerplate's `RestSiteBonusRule` is one. Choose the hook scope in the constructor: `HookType.Run` for run-wide hooks (rooms, rest sites, rewards, map), `HookType.Combat` for combat hooks (turns, cards, damage). Do not subscribe to both from one class; the game would call some hooks twice.

Typical uses: global modifiers ("all healing +25%"), statistics, achievements, quality-of-life behavior.

---

## Config

Add public static properties to `src/ModConfig.cs`; BaseLib generates the UI and persists the values.

| Attribute | Effect |
|---|---|
| `[ConfigSlider(min, max, step, Format = "{0} HP")]` | numeric slider |
| `[ConfigTextInput(TextInputPreset.SafeDisplayName, MaxLength = 16)]` | text box |
| `[ConfigColorPicker(EditAlpha = false)]` | color picker (Color or string property) |
| `[ConfigVisibleIf(nameof(OtherBoolProperty))]` | show only when another option is on |
| `[ConfigHoverTip]` | tooltip from `<KEY>.hover.desc` in `settings_ui.json` |
| `[ConfigSection("Name")]` | group header |
| `[ConfigHideInUI]`, `[ConfigIgnore]`, `[ConfigIgnoreRestoreDefaults]` | persistence and reset control |
| `[ConfigButton]` on a static method | a button |

Labels: `BOILERPLATEMOD-<PROPERTY_SLUG>.title` in `settings_ui.json` (`RestSiteHealBonus` → `REST_SITE_HEAL_BONUS`). React to changes with the `ConfigChanged` event on the config instance (`ModConfigRegistry.Get<ModConfig>()`).

---

## Harmony patches

When no model, hook or BaseLib utility reaches the behavior, patch the game. `ModEntry` already calls `PatchAll` on the assembly, so any class with `[HarmonyPatch]` in `src/Patches/` is applied at startup.

```csharp
[HarmonyPatch(typeof(RelicModel), nameof(RelicModel.IsAllowedInShops), MethodType.Getter)]
internal static class NoShopRelicsPatch
{
    private static void Postfix(RelicModel __instance, ref bool __result)
    {
        if (__instance.Rarity == RelicRarity.Rare) __result = false;
    }
}
```

Rules that keep patches maintainable:

- Target one exact method; pass parameter types for overloads (`[HarmonyPatch(typeof(T), "Name", typeof(Player))]`).
- Prefer `Postfix`. A `Prefix` that returns `false` skips the original and breaks every other mod's expectations.
- Never `.Wait()` or `.Result` on the game's `Task`s; patch a synchronous boundary or use a hook.
- Private members: `AccessTools.Field/Method/Property`, or set `PublicizeSts=true` in `local.props` and reference them directly.
- Write down why the patch exists and which game version you verified it on (the XML comment on the class is the place).
- After a game update, re-decompile the target before trusting the patch.

Transpilers are possible (BaseLib uses many) but are the first thing to break on updates; avoid them unless nothing else works.

---

## Localization

Tables live in `BoilerplateMod/localization/<lang>/<table>.json` and are merged with the game's own tables at load. English is `eng`; the game also ships `deu esp fra ind ita jpn kor pol ptb rus spa tha tur zhs zht`, so a French table goes in `localization/fra/cards.json`.

| Table | Used by |
|---|---|
| `cards.json` | cards: `.title`, `.description`, optional `.selectionScreenPrompt` |
| `relics.json` | relics: `.title`, `.description`, `.flavor`, optional `.eventDescription` |
| `potions.json` | potions: `.title`, `.description` |
| `powers.json` | powers: `.title`, `.description`, `.smartDescription` |
| `events.json` | events: `.title`, `.pages.<PAGE>.description`, `.pages.<PAGE>.options.<KEY>.title/.description` |
| `card_keywords.json` | custom keywords (BaseLib custom enums) |
| `static_hover_tips.json` | custom hover tips |
| `settings_ui.json` | config labels |
| `characters.json`, `ancients.json` | characters and ancients |

Text syntax (all verified against vanilla tables):

| Syntax | Meaning |
|---|---|
| `{Damage:diff()}` | variable with upgrade preview; use for cards |
| `{Block}` | plain variable value; relics, potions, powers |
| `{Cards:plural:card\|cards}` | pluralize on a variable |
| `{Amount:cond:<0?Decreases\|Increases}` | conditional text |
| `{Amount:abs()}` | absolute value |
| `{OnPlayer:your\|[gold]{OwnerName}'s[/gold]}` | power descriptions: owner phrasing |
| `[gold]…[/gold]`, `[blue]…[/blue]`, `[red]…[/red]`, `[green]…[/green]` | keyword, number, negative, positive colors |
| `\n` | line break |

The analyzer fails the build (`STS001`) when a model has no title/description key, which catches typos early. BaseLib's *Simplified Localization* (`#` prefix on a value) offers shorthand such as `!Damage!` for `{Damage:diff()}`; see its wiki page.

---

## Assets

| Asset | Path under `BoilerplateMod/images/` | Size |
|---|---|---|
| card portrait | `card_portraits/<stem>.png`, `card_portraits/big/<stem>.png` | 250x190, 1000x760 |
| relic | `relics/<stem>.png`, `relics/<stem>_outline.png`, `relics/big/<stem>.png` | 94x94, 94x94, 256x256 |
| potion | `potions/<stem>.png`, `potions/outline/<stem>.png` | 256x256 |
| power | `powers/<stem>.png`, `powers/big/<stem>.png` | 64x64, 256x256 |
| mod icon | `../mod_image.png` | 420x420 |

PNG with transparency. Godot imports each image during `dotnet publish`; the `.pck` carries the imported texture. `Res` falls back to the placeholder and logs a warning when a stem is misspelled.

Replacing vanilla art or text: ship files at the vanilla `res://` path inside your pack (for example `res://localization/eng/cards.json` overrides matching keys, `res://images/...` overrides textures); BaseLib's `RelicImageOverridePatch` does conditional relic art. See the ModTemplate wiki page *Replacing Base Game Text & Images*.

Scenes, shaders, audio: put them anywhere under `BoilerplateMod/`; reference them as `res://BoilerplateMod/...`. BaseLib's `NodeFactory` and *Adding Nodes to Scenes* wiki pages cover attaching to existing UI.

---

## Characters

A playable character needs a `CustomCharacterModel` (or `PlaceholderCharacterModel` to borrow vanilla visuals), its own `CustomCardPoolModel`, `CustomRelicPoolModel` and `CustomPotionPoolModel`, a starting deck and relics, character-select and map-marker images, energy icons, and `characters.json` strings. It is the largest kind of mod. Rather than reproduce all of it here:

1. `dotnet new install Alchyr.Sts2.Templates` then `dotnet new alchyrsts2charmod --ModAuthor You -o MyChar` produces a character skeleton with every required override stubbed,
2. copy its `Character/` folder into `src/Content/Characters/` of this project and its `charui/` images into `BoilerplateMod/images/charui/`,
3. point your card/relic/potion base classes at the new pools with `[Pool(typeof(MyCharCardPool))]`.

The BaseLib wiki pages *CustomCharacterModel*, *Creature Visuals* and *Energy Counter* document each override.

---

## Interoperating with other mods

- Hard dependency: add `{ "id": "OtherMod", "min_version": "1.2.0" }` to the manifest; the loader guarantees load order and refuses to load without it.
- Optional integration: check `ModManager.GetLoadedMods().Any(m => m.manifest?.id == "OtherMod")` at runtime and reflect, or use BaseLib's `WhatMod` / mod-interop utilities.
- Expose your own API by keeping public types stable and publishing a NuGet package the same way BaseLib does.

Next: [API cheat sheet](06-api-cheatsheet.md)
