# Changelog

## [Unreleased]

## [1.24.2] - 2026-12-24

### Fixed
- Set `SetFontObject("ChatFontNormal")` before `SetJustifyH("LEFT")` and `SetJustifyV("TOP")` on the `MultiRoute` waypoint EditBox and in `Chrome.CreateSearchBox`'s fallback path so font-object defaults (`CENTER`/`MIDDLE`) do not reset text alignment (`MultiRoute.lua`, `Utils/Chrome.lua`).
- Improve parchment legibility and wrapping in `MultiRoute` (frame height `560 -> 576`, dark ink `#1F1912`, wrapped hint/itinerary/status text), `PhasePanel` (full-opacity slate/gold state buttons preserved on `OnLeave`, dark ink hint), and `TeleportPanel` (acquisition window height `310 -> 334`, wider spacing around the Wowhead link box, wrapped dark-ink unknown-source note).
- Keep Teleport Atlas filter pills synced with programmatic filter state by calling `UpdateAtlasPills(self.frame)` inside `RefreshList()` (`TeleportPanel.lua`).
- Raise `HERO_HEIGHT` (`76 -> 84`) and compute explicit wrapping width for `panel.nextText` in `LayoutPanelButtons` so multi-line next-action labels wrap without clipping (`UI.lua`).
- Set left justification, text insets `(22, 18, 2, 2)`, and placeholder anchor offsets unconditionally in `Chrome.CreateSearchBox` so the magnifying glass icon does not overlap text or placeholders.
- Wrap and size informational rows dynamically in `DestinationSearch` and reset row height, word wrap, tag visibility, and label anchors in `ReleaseAllRows()`.

### Changed
- Re-rendered all 23 published gallery screenshots at `--quality 95` with tight crops, hidden stray HUD elements on standalone views, and German addon strings (`screenshots/*.webp`, `screenshots/render-provenance.txt`).

## [1.24.1] - 2026-12-23

### Fixed
- Clear `NormalTexture`, `PushedTexture`, and `HighlightTexture` instead of setting `""` on pooled secure overlay buttons (`SecureButtons.lua`, `TeleportPanel.lua`, `UI.lua`) so owned Teleport Atlas icons are no longer occluded by an empty-path fallback texture in simulated/fallback rendering.
- Increase Route Drawer continent header contrast on parchment (`INK_PRIMARY` over a lighter tint) and anchor step text with `TOPLEFT`/`TOPRIGHT` against a fixed right reserve so wrapped subtitles no longer clip before row action buttons.
- Fix German localization umlaut (`DEST_SEARCH_CITIES`: `Staedte` → `Städte`).

### Changed
- Refreshed gallery, player, feature, and ATT review screenshots for the v4 UI (`1.24.1`) and updated `screenshots/render-provenance.txt` and `README.md`.

## [1.24.0] - 2026-12-23

### Added
- v4 Blizzard-native 4-tier chrome architecture (`Utils/Chrome.lua`): Live Travel Strip HUD (default compact display), parchment Route Details Drawer, standalone War Table Teleport Atlas (`Tiles`, `Table`, `Journal` views, Favorites, Hero's Path filter, Pin toggle, live search, empty state), and obsidian-bezel Wayfinder spotlight search (`/qr to`).
- Global keybindings (`Bindings.xml`) for Open Wayfinder, Toggle Teleport Atlas, Toggle Live Travel Strip, and Use/Advance Next Route Step.
- Native `Menu.ModifyMenu` right-click context menu integration (`Modules/ContextMenus.lua`) for Quest Tracker, Quest Log, Party/Raid units, and LFG search results.
- Circular World Map button with Top-5 nearby teleports & zone-route flyout (`Modules/WorldMapIntegration.lua`).
- Centralized `Utils/Defaults.lua` with `DB_VERSION = 2` migration, boundary validators (`QR.IsPublic*`, `QR.EscapeUI`), and opt-out toggles under Blizzard UI Integrations in Settings.
- Pre-click 2-click equippable tooltip hint (`QR.AddEquippableTooltipHint`), parchment-safe WCAG AA hex constants, and `TravelRequirements:GetActivePhase`.

### Changed
- Default `routeViewMode` is `"compact"` (Live Travel Strip), `questButtonMode` is `"supertracked"`, and `mapClickModifier` is `"off"` (opt-in `shift-right`, `alt-right`, `ctrl-right`).
- Diagnostics controls moved into a dedicated **Diagnostics** subcategory inside Settings.
- Removed deprecated v3 UI modules (`MiniTeleportPanel.lua`, `MapSidebar.lua`, `MapTeleportButton.lua`, `DungeonPicker.lua`, `RouteHelp.lua`, `SettingsHeader.xml`).

### Fixed
- Wayfinder freeze when opening destination search: `GetWatchedQuestWaypoints` and `GetSearchQuestWaypoints` now share a single `scanBatch` across quests instead of repeating `GetQuestsOnMap` scans per unresolved quest (measured at 1,208 ms with 77 quests and 66 scans in the 2026-12-22 retail trace).
- Skip full graph rebuilds on `PLAYER_MOUNT_DISPLAY_CHANGED` and `PLAYER_CONTROL_GAINED` when map, flight permission, and movement speeds are unchanged.
- Slice conditional transition nodes and edges (`step:portals`) into chunks of 32 during background graph builds, keeping coroutine yields outside `pcall`.
- Filter Encounter Journal overview entry `1319` (Keystone Dungeons) in `DungeonData` and add fallback entrance coordinates for `1324` (The Unbinding of Kith'ix) in Vaults of Atal'Utek (`2509`).
- Report `trackerShowing` and count an open `RouteTracker` in `wasShowing` inside `Diagnostics:TraceWindow`.
- Security/taint hardening: strict `destination`/`from`/`to` validation in `QuickRouteAPI:RejectStep`, `latestByOwner` cleanup in `Cancel`, newline/secret guards on `macrotext`, `[nocombat]` equippable support in `UpdateNextStepBinding`, SavedVariables corruption guards, `issecretvalue` guards across WoW 12.0+ API boundaries, `QR.EscapeUI` escaping at link/display boundaries, and `scripts/package_addon.sh` safety checks.
- Performance & stability: prevented double rebuild on `TeleportPanel:Show()`, fixed premature `CooldownTracker` expiry timer wedge, debounced cooldown scans in `QuestTeleportButtons` (respecting `"off"` mode), switched `UNIT_SPELLCAST_*` to `RegisterUnitEvent(..., "player")`, guarded optional events and `Enum.QuestTag.Delve` / `SetGradient` for Forever/Classic, detached `ZoneSurvey` `OnUpdate` when disabled, and added negative caching in `DestinationCatalog`.
- UI/UX & localization: fixed `RouteTracker` `actionBorder` layer, final-step banner anchor, clickable empty state, and multi-line message height; fixed parchment contrast and `|r` resets on Acquisition & Route Drawers; dynamic `nextText`/`timeDetail` anchors and `deDE` button sizing; `CurrencyPopupButton` overlay `OnHide` cleanup & conditional right-click hint; `WorldMapIntegration` strata for maximized map; accurate `/qrhelp`, Addon Compartment, Minimap, and World Map tooltips; 100% `enUS`/`deDE` key parity.

## [1.23.2] - 2026-12-10

### Changed
- Login no longer holds a frame for the travel graph. QuickRoute built the graph in one piece 2 seconds after login, which took 140 to 245 ms in the frame where other addons start too. It now builds the graph across frames in the background. A route asked for before the build ends waits for it.

## [1.23.1] - 2026-12-04

### Fixed
- Route to a destination in Quel'Thalas, such as a quest objective near Silvermoon City, when the game gives the point on the Eastern Kingdoms map. Before, the route search stopped on the Quel'Thalas map and found no way.

## [1.23.0] - 2026-12-03

### Added
- Route to a vendor from the currency window. The options popup of a currency in the Currency tab shows "QuickRoute to vendor" when a known vendor takes the currency. Without a vendor it offers "QuickRoute to seller" when this character has seen a merchant selling the currency, and "QuickRoute to Abundance" for the Shard of Dundun, which routes to the place of abundance that is active now.
- Trader's Tender routes to the nearest Trading Post your faction can use, and the Nebulous Voidcore routes to Orin Straylight in Silvermoon City, who gives one a week through a quest.
- For Untainted Mana-Crystals, the currency popup notes that Zah'ran appears only at the end of a Delve of tier 6 or higher, and offers a button that summons the Delve-O-Bot 7001 when the character knows it. The button hides itself in a fight.
- Searching for a currency lists the vendors that take it, above the catalogue results, and selecting one routes there.
- Twelve more hearthstone toys, such as the Lightcalled Hearthstone, route to the bound inn. The Tome of Town Portal goes to the bound inn too, instead of Dalaran (Broken Isles).
- The route tab shows the route as a travel plan: one timeline node per step, a header for each continent with its step count and time, the current step marked "Now", and labelled buttons for it: "Use", "Set waypoint" and "Step not possible".
- A compact route tracker below the minimap, switched on with "Compact" in the route toolbar and back with "Window". It keeps its own position.
- A help overlay ("?" in the route toolbar) that explains six controls of the route window. It opens by itself the first time the route window is shown.
- The Quick Teleports popup can be dragged, keeps its position, and offers three views in its title bar: tiles, a map table that shows each teleport on its continent map, and a journal list.
- Optional travel observations (setting "Travel observations", `/qrdata on|off|clear`), off by default. While on, they record locally how teleports and routes behave: landings, unknown teleports, routes that found no way, step and calculation times, refused steps, and currencies with no known vendor.

### Changed
- The route tab has one toolbar row: the destination search, "Refresh", a pending dungeon offer, and "More", a menu with Multi-route, Currency vendors, Zone phases, Copy Debug and Zone Info.
- The Quick Teleports popup closes after a teleport or "Summon Mount" is used. The first click on an equippable teleport that is not worn only equips it, so the popup stays open for the second click.
- The quest tracker's teleport buttons calculate their routes as background work of 2 ms per frame (6 ms while a route you asked for waits behind it). They wait while in combat and for 10 seconds after a fight unless such a route waits, start at most 20 routes a minute, and are not recalculated inside a dungeon, raid, scenario, battleground or arena.
- Interface bumped to 120107 for WoW 12.1.7, so the client no longer lists the addon as out of date. The NPC ID is still read from a creature GUID after 12.1.7 obscures its server and spawn parts.
- The diagnostic trace keeps its log lines in a ring of their own and folds repeats, so background logging no longer pushes out window, waypoint and event entries. The save reminder's fill bar starts at 0 % after every reload.

### Fixed
- Open the route window by itself only when the new waypoint lies in another zone than the player. Before, accepting or turning in a quest opened it in the quest giver's dialog. On WoW Forever an Alliance character is also routed through the portal in Dalaran to Stormwind.
- "Teleport Home" in the Quick Teleports popup teleports to the player's house. Before, the row did nothing.
- Offer the Potion of Venomous Return only for a route that starts inside the Vaults of Atal'Utek, the only place it works. The travel observations record a teleport use the game refuses, so other items with such a limit can be found.
- A teleport started from an NPC's dialog is filed under that NPC in the travel observations, not under a spell cast just before it.

## [1.22.0] - 2026-11-10

### Added
- Load on WoW Forever (interface 16001) through `QuickRoute_Camelot.toc`, with a Forever data set: flight points, flight paths, ships and zeppelins from the Forever client's own tables, and zone neighbours, inns, dungeon entrances and service points converted from the retail positions. Forever routes never use retail data. Neighbours of Alterac Mountains, the Riverglades and Shen'dralas are estimated from the map outlines until crossings are observed.
- Optional diagnostic trace (setting "Diagnostic trace"). While on, it keeps window opens with their cause, waypoint changes, quest, NPC and travel events in SavedVariables, at most about 17,000 entries or 6 MiB.
- A reminder that offers a reload while the diagnostic trace or the zone survey has unsaved data, because WoW writes addon data only on `/reload` or logout. It never appears in combat, on a flight, in a loading screen or in an instance, and it closes itself after 30 seconds. It can be switched off, and its interval set, in the settings.
- A settings checkbox for the zone survey.

### Changed
- The zone survey is off unless switched on. Versions 1.16.0 to 1.21.2 switched it on by themselves, so this version turns that automatic setting off once and says so in chat. Recorded crossings are kept.
- The zone survey records a crossing during a taxi flight separately from a crossing on foot.

### Fixed
- Route through a flight master in a zone that has no other route node, such as Redridge Mountains or Loch Modan. Before, such a flight master was not used.

## [1.21.2] - 2026-11-09

### Fixed
- Start a route on foot when the player stands in a sub-zone the addon does not know, such as a district of Silvermoon City, a cave or a phased copy of a zone. The position is placed on the parent zone. Before, the route started with a hearthstone or a teleport, and without one there was no route at all.
- Record a loading-screen arrival in the zone survey on the zone the player lands in, also when the client briefly reports the continent first. Before, the zone counted a walk from the continent, and the crossing from the real origin was lost.

## [1.21.1] - 2026-10-21

### Changed
- Interface bumped to 120105 for WoW 12.1.5, so the client no longer lists the addon as out of date.

### Fixed
- Land the Personal Key to the Arcantina in the Arcantina, where it actually arrives, and continue the route through the Arcantina exit to Silvermoon City. Before, the route started in Silvermoon City and skipped the way out.
- Connect Northshire, Atal'Aman, City of Threads - Lower and The Grudge Pit on foot to the zones around them. Players were observed walking between them without a loading screen, and the addon did not list them.

## [1.21.0] - 2026-09-23

### Added
- Ask how to read a pasted waypoint whose comma could be a decimal mark or the separator between the two values, such as `/way #2393 50,57 56 Treasure`. The trip window shows both readings and imports nothing until one is picked.
- Let another addon name an `owner` when it asks `QuickRouteAPI` for a route. A new request replaces only the same owner's earlier one, including an answer that was calculated but not yet delivered.

### Changed
- **For addon authors:** `QuickRouteAPI` is now contract version 2. A request no longer replaces another addon's request: without an `owner`, requests run independently. An addon that relied on its second request replacing its first passes the same `owner` on both, or cancels the first. At most eight requests wait at once; past that, the callback receives the retryable failure `busy`. The undocumented `QuickRouteAPI:NotifySuperseded()` is removed.
- Calculate the route for the route panel, a map click and `/qrwp` in budgeted slices across frames, as the dungeon group offer and `QuickRouteAPI` requests already were. The window opens when the route is ready rather than after a frozen frame. Requests from different sources queue instead of cancelling each other.
- Read a coordinate in a pasted waypoint as one whole token, so a decimal comma is no longer split into a coordinate and a label. A pair that mixes a decimal point and a decimal comma is refused as ambiguous.

### Fixed
- Keep the route window closed when a route arrives after the player closed it: from a map click, `/qrwp`, a trip leg or a currency vendor search. A window that was closed when the route was asked for still opens.
- Stay inside a dungeon quest's instance instead of routing back to its entrance.
- Drop a dungeon route whose group offer has already ended, and resolve the offered dungeon from its group finder activity correctly.

## [1.20.0] - 2026-09-22

### Added
- Resolve known hearthstone inns from their localized bind name without requiring a first use. Use a compact, sourced inn catalogue and retain observed character bindings as the preferred destination. Morgenluft defaults to its current Midnight version until an actual binding or arrival is observed.
- Explain automatically inferred inn positions in hearthstone tooltips. Catalogue coordinates are approximate; successful observed arrivals refine them.
- Offer a route to a dungeon entrance when a group invitation is accepted. The trip the player was on is suspended and comes back when the offer ends.
- Give the destination an owner. A destination the player chose can be locked, an interruption suspends it instead of replacing it, and the suspended trip is restored still locked.
- Add `QuickRouteAPI`, a versioned contract other addons can ask for a route through. It answers with a detached result or a named failure, states what the estimate assumes, and never sets a waypoint or starts travel.
- Say what a destination is, not only where: objective, hand-in, reference, prerequisite, acquisition, service, entrance or hub. A quest that is not in this character's log is a reference rather than an active objective.
- Record where a coordinate came from, in a closed vocabulary of surveyed, estimated, reference and unverified, with a counted pin on the service points that carry none.
- Accept the waypoint forms players actually paste into the trip window, including several `/way` lines on one line, decimal commas and guide text around them.

### Changed
- Order destination search results by what was typed: exact name, then prefix, then word start, then substring, alphabetical within each rank.
- Offer the shared Silvermoon hub to both factions. It was marked Horde, so the search filtered it out for Alliance characters.
- Price a leg on a map the player is not standing on from what that zone allows, rather than from what the client reports about the current one.

### Fixed
- Say why a route could not be produced instead of returning nothing: the position is not available yet, the route needs something this character does not have, a refused step was the only way, or no connection is known at all. Those need different responses from the player.
- Bound what a single route calculation may spend in one frame. A long search now continues across frames instead of holding the client.
- Let the player refuse a step they cannot use. QuickRoute keeps the destination, drops that one connection for this route and looks for another way; right-clicking Refresh takes the refusals back.
- Keep the approach when consecutive steps are summarised into one row, so a merged row still leads where its hops did.

## [1.19.0] - 2026-09-11

### Added
- Learn an existing hearthstone binding from its successful observed arrival. Unknown landing points now have a tooltip explaining how to make them available to routing.
- Derive faction-specific flight networks from directed client taxi paths, including connected Khaz Algar zones on different world maps. Flight durations remain estimates.
- Record both ends of observed zone crossings, with validated saved data and global memory limits. Observations remain candidates rather than automatically trusted portals.

### Fixed
- Stop routing Death Gate to an assumed Eastern Plaguelands landing; use confirmed Legion class-hall state and exclude unresolved return or quest-diversion destinations.
- Reconsider quest recommendations when personal cooldowns expire while standing still, after combat, and when a binding changes between queued quest updates.
- Share map-wide quest lookups within a refresh without hiding newly available objectives. The controlled cold-refresh workload uses 96% fewer map reads and allocates about 59% less temporary Lua memory.
- Count loading-screen duration once for teleport and portal estimates, and preserve loading-free floor transitions.
- Connect the outdoor Draenor garrisons with their host zones. Keep return flights dependent on the player's discovered flight points.

## [1.18.5] - 2026-09-09

### Fixed
- Stopped treating the global cooldown as a reason to reconsider every tracked quest's teleport. Items and toys share it, so pressing any ability at all made all of them briefly unavailable and cost a route calculation per tracked quest — 13.8 ms on every keypress with 52 teleports and 25 quests tracked.
- Stopped re-routing when the player crosses an invisible grid line. Whether a computed route still applies is now a question of how far the player has moved from where it was computed, so circling an objective or strafing across one spot no longer recomputes anything — measured at 80 route calculations for ten small steps back and forth across a boundary, and none after.

## [1.18.4] - 2026-09-09

### Fixed
- Stopped rebuilding the whole travel graph whenever the client reported a spell change. That fires constantly for reasons unrelated to travel, and each one cost a rebuild plus a route for every tracked quest — measured at 44 ms in a single frame, which is the stutter that remained after 1.18.3. A rebuild now happens when the teleports or the character's own capabilities actually changed.
- Kept the teleport a quest button offers in step with the quest when its objective moves to another part of the same zone, not only to another zone.

## [1.18.3] - 2026-09-09

### Fixed
- Stopped recomputing every tracked quest's route when the quest arrow moves to another quest, or when a quest is added to or removed from the tracker. Neither changes any other quest's route, and with 25 quests tracked each one cost about 18 ms.
- Kept the quest teleport a button offers in step with the quest: a route is now discarded when the quest's objective moves to another zone, which it can do without the player moving at all.
- Kept the cached routes across a fight instead of emptying them, which used to move a full recomputation to the moment combat ended.

### Changed
- Asked the client for far less. Cooldowns are read once per refresh rather than once per route, and zone names, quest titles and spell cast times are no longer re-read for answers that cannot have changed.
- Stopped allocating and re-anchoring the quest teleport buttons five times a second while they are on screen; they are repositioned when their tracker block actually moves.

## [1.18.2] - 2026-09-09

### Fixed
- Stopped recalculating every tracked quest's route about once a second while moving, which stuttered the game and grew more expensive the more addons were installed. Routes are now reused until the player has actually moved a meaningful distance, changed zone, or changed which quests are tracked.
- Left the game alone during combat. Routes, inventory scans and zone survey records are no longer computed mid-fight; the postponed work runs once the fight is over, except a zone crossing, which is dropped rather than recorded late against the wrong position.

## [1.18.1] - 2026-09-07

### Fixed
- Filled the native top and left gutters around the Settings header background while preserving the positions of its controls and settings list.
- Sized grouped teleport cards to the actual scroll viewport so the last column and its status indicators are fully visible.
- Displayed identical destination and zone names only once in route subtitles.

### Documentation
- Refreshed the screenshot gallery with corrected simulator corners and the measured native Settings background color. Added active trip and paired Uldum phase examples, plus reproducible scene and renderer provenance.

## [1.18.0] - 2026-09-07

### Added
- Added optional ATT searches for cached item and NPC names, item links and numeric IDs, with verified source coordinates, bounded background work and live checks when selecting a result.
- Added routes to independently located ATT vendors and quest givers. Item purchase reputation is shown separately from access to a confirmed vendor, so players can visit Vilo before they can buy the Broker Translocation Matrix.
- Marked missing teleports as currently unobtainable when all recorded ATT sources explicitly establish that status. Existing unlocks and unknown or mixed-source availability remain unchanged.

### Fixed
- Reduced background quest-route CPU work during movement by validating the chosen route's phase requirements before scanning unrelated graph connections.
- Kept unchanged quest-tracker teleport buttons visible and attached during asynchronous refreshes; retired obsolete choices individually and corrected icons when a reused button changes action.
- Reused quest-map scan results within each target lookup, avoiding repeated native API calls for unresolved intermediate objectives.
- Built currency, quest and search indexes only when needed, and bounded the quest-coordinate cache to 256 entries while retaining its freshness and retry rules.
- Released obsolete travel graphs held by expired or lower-priority quest-button cache entries, including when disabling the feature.
- Reduced temporary route allocations and graph memory by storing single travel methods without redundant option containers and removing unused index rebuilds.
- Avoided full travel-graph rebuilds for ordinary bag updates when teleport options are unchanged; capability, equipment and real inventory changes still invalidate routes.
- Kept inactive quest-button icons briefly in place across missing route/position data, retried recovery without stale clickable actions, and confirmed returning teleport recommendations during flight before showing them again.
- Projected player origins through verified microzone map transforms and preserved current-map flight speed; tracker buttons no longer collide with achievement/recipe blocks sharing a numeric ID.
- Excluded the global cooldown from teleport-spell readiness through the native duration API, while preserving real personal cooldowns and safe handling of restricted timing data.

### Validation
- Added reproducible Lua movement/heap benchmarks and regressions for phase detours, button continuity, pooled replacements, independent catalogue indexes and cache eviction. See the [performance investigation](docs/PERFORMANCE-REVIEW-2026-09-06.md) for measurements and limits.
- Validated ATT source access, unavailable acquisitions, cancelled searches and UI layouts with regression tests and six simulator views. See the [ATT acquisition review](docs/ATT-ACQUISITION-REVIEW-2026-09-07.md) for data contracts and live-client verification limits.

## [1.17.0] - 2026-09-05

### Added
- Missing-item acquisition help: direct ATT popouts, a QuickRoute source window, available requirements and source routing only where a position is recorded.
- Indexed retail NPC, quest-reference, independently located quest-giver and currency-vendor catalogues with pinned AllTheThings provenance and a non-executing update generator.
- Currency vendor selection and nearest-time routing, combining access-filtered reference data with per-character merchant observations.
- Multi-destination trips with TomTom/paste import, whole-order optimization, per-character saved progress, bounded background calculations and live replanning of each leg.
- Phase-aware routes through seven Zidormi regions, explicit phase-switch instructions and visible controls for unknown phase state.
- Attributed travel choices, hidden shortcuts, individually unlocked Mole Machine destinations, faction garrisons/shipyards and observed camp/housing destinations.

### Fixed
- Restricted neutral characters to neutral flight masters, preserving their available flight network without offering hostile faction services.
- Disabled parent-level binding on detached secure teleport buttons, which conflicted with the window-layer changes and left owned icons/click areas behind the panel in the installed client.
- Replaced unsupported map-header and requirement glyphs with native UI artwork; moved compact settings branding into the native header above its divider.
- Made currency vendor wording describe shortest estimated travel time and restricted racial toys to eligible characters rather than account-wide ownership.
- Kept the main window's header and tabs on screen at high preferred scales, including resolution changes.
- Removed stale route actions and navigation after errors, target changes and cancelled delayed updates; preserved native map pins replaced by the player.
- Revalidated live quest targets and currency offers when selecting search results; made empty vendor lists and incomplete translated-name coverage explicit.
- Corrected surveyed Silvermoon services and engineering auctioneer positions/access instead of reusing old city coordinates.
- Shared current-character spell knowledge across teleport views and refreshed active controls when real cooldown state changes.
- Preserved resolved map destinations, current-map state and secure actions when reopening or expanding the sidebar.
- Kept the main window above game controls and secondary windows above its secure teleport buttons, with combat-safe layer updates.
- Made main and secondary window backgrounds opaque so underlying labels and game controls do not show through their text.
- Removed invented travel connections, preserved parallel transport alternatives and final walks, and projected map coordinates instead of changing their map identity alone.
- Corrected discovered flight-master handling and added sourced flight endpoints omitted by one-master-per-zone selection.
- Enforced actual ownership, engineering usability, access requirements, riding capability and client-provided movement/cast-time data.
- Hardened recycled secure buttons, equipment restoration, secondary clicks, combat visibility and malformed saved settings/window positions.
- Routed quest tracker shortcuts through the calculated first action, with bounded per-frame refreshes and movement-aware caching.
- Prevented asynchronous vendor/trip results from mixing origins or replacing a newer destination; current merchant observations also override removed catalogue currency offers.
- Kept generic quest references distinct from objectives and turn-ins; removed unrelated dungeon entrance fallbacks and random teleport midpoint guesses.
- Packaged the complete addon tree with its source manifests and licenses; missing TOC files or required notices now block creation of a release archive.

### Validation
- Release tags must match the packaged TOC version; the tag pipeline also runs the Python generator/package tests and requires successful HTTP 2xx responses from addon stores.
- The [player workflow follow-up](docs/PLAYER-WORKFLOW-REVIEW-2026-09-05.md) records the five live reports, additional independently reproduced defects and the limits of simulated visual checks.
- See [review](docs/REVIEW-2026-09-05.md), [catalogue provenance](docs/DESTINATION-DATA.md) and [retail acceptance](docs/RETAIL-ACCEPTANCE.md). In-client acceptance is required before describing the release as fully validated in retail.

## [1.16.0] - 2026-09-03

### Added
- `/qrsurvey` records what the client says about each map you stand on, and `/qrdiag` records Lua errors and teleport-list rebuilds. Both keep their results across sessions, for the questions that can only be answered from a running game.
- The settings page opens with the header from the design ("C2"): the logo, the addon's name, a subtitle, a line with version and author and the site below it, drawn over a travel network with one route in gold; below it a status bar that says whether TomTom was found (and which version), how many teleports the character has, and a button that opens the route window. The settings themselves are unchanged, and Blizzard's own Defaults button stays where it is.

### Changed
- The teleport cards picture the destination, not the teleport: the banner shows the middle of the destination's zone map (its two centre tiles, side by side), a little darker and less saturated so the name on it and the icons under it stand out. Destinations without a map of their own get the map that stands for them: the garrison and the housing plot their faction's map, a random location on a continent that continent, a random delve Khaz Algar, a random location worldwide the Azeroth map. Only the bound location and the camp keep the icon of their first teleport as the picture.
- The teleport cards are the picture cards of the design ("K2"): a 68px banner carrying the group's icon, scaled to the card's width and cut to the banner rather than squashed, with the destination and its continent at the banner's foot; below it the teleport icons and a round status dot. The window opens at the 820px the cards were designed for, three columns of them; at the former 500px they fell into a single column.

### Fixed
- Labels that do not fit are shortened rather than cut mid-word. The teleport inventory's filter button carries the chosen filter and the grouping setting together, so "Usable Now, Group by Destination" reached it as "Usable Now, Gr"; it is now as wide as the longest label its menu can produce, in every language. In the quick-teleport list the name and destination columns were a fixed 100px whatever the panel's width, which is narrower than the row they sit in: they follow the row now, the panel is 380px wide, and a name still too long for its column ends in an ellipsis. The full name was always in the row's tooltip.
- The Kirin Tor Beacon, the Sunreaver Beacon and the Mobile Telemancy Beacon no longer count as ready everywhere. The game accepts the first two only on Isle of Thunder and in the Throne of Thunder, the third only in Suramar; away from there they read NOT HERE in the teleport inventory, the "usable" filter hides them, and the quick-teleport list and the map sidebar leave them out. The data carries the maps as `usableOnMaps`, next to the free-text `restriction` that was already there.
- The map sidebar's rows show their names and destinations again, and so do the list rows of the teleport inventory. Each text was set and then cleared by a `SetTextToFit()` call without a text, which the client reads as an empty string. The test double had made that call a no-op, which is why no test saw it; it now behaves like the client.
- "Teleport Home" works. The button cast it through the spellbook, and the housing teleport is granted rather than learned, so clicking it did nothing at all — no cast, no error. Spells you can use without having learned them are now cast by name.
- The teleport list no longer empties itself after a teleport. The bag rescan a teleport triggers lands during the loading screen that follows it, where the game answers "no bags" rather than declining, and the scan wrote that down as an empty inventory. With the availability filter on "usable" the list then had nothing left to show, until the window was closed and reopened. A scan that cannot read the bags at all now keeps the previous one.
- Teleport cloaks and rings no longer report that the item was not found. The button always tried to equip first, which searches the bags only, so aiming it at something already on the character failed on that line and never reached the teleport. An item already in its slot is now used straight from the slot. One you are not wearing takes two clicks — equipping and using cannot happen in the same one, because the item reaches the slot only after the server answers — so the first click equips and says so.
- `/qrverifymap` answered "nothing in the addon's data points at this map" for zones that have a flight master, because it never looked at flight points or portals. Its service check could not report anything for any map at all.
- Six zones had a flight master in the data and no flight edge in the graph. The client ships a second set of zone maps that repeats zones under different IDs, and the flight-point generator was filing masters under those: Azsuna as 1187 rather than 630, Isle of Dorn as 2271 rather than 2248, and the same for Bastion, The Ringing Deeps, Hallowfall and Harandar. Five of those IDs are ones the addon's zone tables do not know at all. Azj-Kahet had two entries and keeps the right one. No route changes as a result — 0 of 1824 measured routes into those zones and 0 of 306 to the faction capitals — but the graph gains 18 flight edges that were previously attached to nothing.
- Teleport items you are wearing work again. Eleven of them sit in slots the inventory scan never looked at — the six guild cloaks and Mountebank's Colorful Cloak on the back, three pairs of slippers on the feet, and the Blessed Medallion of Karabor on the neck — so while worn they counted as not owned and the panel drew a plain icon with nothing behind it. The slot list is now taken from the item data instead of being kept by hand.
- Zen Pilgrimage sends Monks to Kun-Lai Summit, where it actually lands. It pointed at a Karazhan instance floor on another continent, and now carries the landing position rather than the middle of the zone.
- Dalaran is one place in the route graph again. Three teleports and a mage portal called their destination "Dalaran (Legion)" while the rest of the addon called the same spot "Dalaran (Broken Isles)", so anyone holding a Dalaran teleport got two nodes at identical coordinates with the portals attached to one and the teleport to the other.
- No more routes to a bank or auction house in Darnassus or Undercity. Both cities were destroyed in Battle for Azeroth, and the maps the client still ships are the pre-destruction versions a character only reaches by asking Zidormi to send them back — so the five services the addon listed there are not standing in the present day. Both cities keep their graph nodes, because standing on those maps is possible and a character who is there needs a way out; no route changes as a result.

## [1.15.0] - 2026-08-31

### Fixed
- A pandaren who picks a faction is routed as that faction straight away. The addon read the faction once and kept the answer, so a character who chose Horde was routed as neutral until the next reload.
- Flight masters are filed under the zone their own name states. Zone boxes overlap, and picking the smallest containing one put 185 of them in a neighbouring zone — Darkshire under Deadwind Pass, New Kargath under Searing Gorge, Ratchet under Valley of Trials. Six more zones have a flight master as a result, nine gain a faction's access, and none loses any.

## [1.14.0] - 2026-08-31

### Fixed
- Flight routes use your own faction's flight masters. 74 of the 141 flight zones were represented by a node only one side can reach, and 45 of those had a master for the other faction that the data was discarding — The Hinterlands sent Horde players to Aerie Peak, Ashenvale to Astranaar. Zones with no master for your faction no longer get a flight edge at all.

## [1.13.0] - 2026-08-31

### Added
- Flight paths are part of the travel graph. 141 zones with a flight master, positioned from the client's own tables and connected where the player has discovered them. A flight step's waypoint is the flight master itself. Measured for a character with no teleports routing to Stormwind: 18 zones get a faster route and none get a slower one; Silithus drops from 855 to 542 seconds and Mount Hyjal from 705 to 418.

## [1.12.0] - 2026-08-31

### Fixed
- Two test files left shared state behind, so the suite passed in one file order and failed in others: a mock frame method deleted rather than restored, and two saved-variables keys. CI now runs both orders.
- The last-resort node connection in continent routing took whichever candidate Lua's hash order yielded, behind variables named as if it searched for the cheapest. It is deterministic now.
- A character with no teleports had no route at all from anywhere the graph has no other node for -- Thunder Bluff, Darnassus, Ashran and 26 other zones. The player node was only connected by the teleports they owned, and by nothing else until they moved.

### Added
- `/qrdungeons` opens the dungeon and raid picker. The module shipped in every release but nothing ever initialized it or opened it, so it was unreachable.
- A teleport step rendered during combat is dimmed. It gets no Use button under lockdown, so it used to look identical to a step whose teleport is unavailable.
- `/qrverifymap [mapID]` reports what the client says about a map and what the addon believes about it, side by side, in the copyable window. For the questions that cannot be answered from the data — which map a teleport actually lands on, whether a service is still there.
- Dungeon and raid teleports the player knows are now routes. A character with the Mythic+ teleport for a dungeon was sent there on foot: the addon knew the entrance and knew the spell, and nothing connected the two.

## [1.11.0] - 2026-08-31

### Fixed
- Interface bumped to 120100 for WoW 12.1.0; the addon was flagged out of date and skipped at load
- Spell teleports reported as permanently off cooldown on 12.x
- SecureButtons failed to load, raising a Lua error on every login
- Twelve dungeon entrances bound to the wrong Encounter Journal instance
- Twelve dungeon-entrance zone constants pointing at the wrong map
- Nine maps that are not walkable zones -- dungeons, raids, continents and an orphan duplicate -- used as if they were
- The Veiled Stair modelled as an island reached by boat, its adjacency block holding Isle of Thunder's neighbours
- Crucible of Storms registered on the Kul Tiras continent map instead of Stormsong Valley
- Four Tol Barad teleports pointing at a map with no continent and no neighbours
- Silvermoon services and portals on the map the city left behind when Midnight revamped it
- Teleport entries the live client contradicts
- Routes computed after a zone change started in the zone the player had just left
- Continent routing erasing the measured walk edges inside a city
- Teleport edge weights frozen at graph-build time, so cooldowns stopped being considered
- Walking distances priced by one hard-coded scale for every map in the game instead of the map's real size
- Quest teleport buttons hidden whenever the objective tracker had a shape this code did not know
- Use buttons missing from a route rendered during combat, with nothing to restore them
- Quest waypoints: the native map pin QuickRoute set was never taken back, so it kept outranking the player's tracked quest; the transit-hub fallback ran before the dungeon-entrance lookup and hid it; and both confirmations printed English regardless of locale
- The minimap teleport panel left one separator frame behind on every refresh
- Secure buttons never returned when a window closed, and the minimap teleport panel keeping its buttons on screen for the whole fight
- An unguarded call to GetSpellInfo, removed in 11.0.2, in the teleport panel's icon lookup -- reached whenever spell data is not cached yet, which is the state right after login
- Dead branches left behind by two API changes that were guarded: the GetQuestLogIndexByID rename, and SetPortraitToTexture's removal in 12.0.0, whose fallback had been drawing a square portrait ever since
- Item and icon lookups moved to the C_Item and C_Spell namespaces
- Releases published without having been linted, and store uploads that failed silently

### Added
- The Coiled Isle, Vaults of Atal'Utek, Val, Naigtal and the two housing zones
- Eight dungeon and raid entrances from patches 11.1 through 12.1.0
- Delve-O-Bot 7001

## [1.10.1] - 2026-03-08

### Added
- detect Homestead teleport via C_Spell.IsSpellUsable

### Fixed
- show Homestead teleport in MiniTeleportPanel and TeleportPanel
- add spell diagnostics to /qrextract header and fix teleport extract
- scan GeneralTeleportSpells and add teleport verification to /qrextract

### Other
- bump version to 1.10.1

## [1.10.0] - 2026-03-08

### Added
- improve TomTom waypoints, portal-through routing, and data extraction

### Fixed
- restore StandalonePortals after portal-through tests
- restore TomTom "from" option for waypoint source display
- update TOC version to 1.9.0
- TomTom "from" field shows "QuickRoute" instead of player zone
- use zone name instead of generic "Map Pin" for waypoint titles
- correct Harandar mapID from 2576 to 2413

### Other
- persist git hooks in repo and remove unused TomTom "from" opt

## [1.9.0] - 2026-03-05

### Added
- add Personal Key to the Arcantina teleport toy

## [1.8.1] - 2026-03-05

### Added
- improve quest coordinate resolution with header→zone and broad scan fallbacks

## [1.8.0] - 2026-03-05

### Added
- track and clean up TomTom waypoints set by QuickRoute

### Fixed
- add debug trace for quest negative cache hits

## [1.7.0] - 2026-03-04

### Added
- add tracked quests to destination search dropdown

### Fixed
- quest waypoint beats TomTom when quest is super-tracked
- add Docker fallback to lint.sh and enable pre-commit luacheck
- add Enum to luacheckrc globals
- make release workflow failsafe when release already exists

## [1.6.0] - 2026-03-04

### Added
- improve quest-to-dungeon routing with Blizzard API enhancements

### Fixed
- prevent stale saved destination when quest has no coordinates

### Other
- bump version to 1.6.0
- use named zone constants in DungeonEntrances and include Textures in release

## [1.5.0] - 2026-02-17

### Added
- add screenshot tooling and clean up unused library dependencies
- export localization to CurseForge on release

### Fixed
- align Use button vertically with Nav button in step cards
- step card button alignment and updated screenshots
- remove green brand accent border from all windows
- add Screenshot and SLASH_QRSCREENSHOT1 to luacheckrc globals
- show all 3 screenshots in single row, remove broken image
- add Screenshot() mock and tests for /qrscreenshot command
- add /qrscreenshot to help listing and README
- use lua_additive_table format for CurseForge localization import

### Other
- bump version to 1.5.0
- add cropped screenshots for README and addon listings
- add manual localization upload workflow

## [1.4.0] - 2026-02-16

### Added
- show zone and continent on step detail line
- Nav button as 28x28 icon and destination in step action line
- localized city region tags in destination search
- card-style route step rendering with two-line layout
- destination locking via _pendingPOIRoute pattern
- absorb redundant walk steps after transport to same map
- add ServiceRouter module, localization, search integration, and dropdown close fix
- add /qr ah|bank|void|craft slash commands for service routing
- add static service POI data for AH, Bank, Void Storage, Crafting Table

### Fixed
- Use button as 28x28 icon and replace unprintable arrow char
- correct continent mapIDs and enable BFA cross-continent routing
- robust suppress-refresh for POI routing, city zone labels, select-all search
- use per-service nearest keys for gender-correct translations
- suppress waypoint event re-trigger and fix gendered translations
- search/dropdown selection routes to selected target instead of mappin
- localize all user-visible strings and improve test coverage

### Other
- add config/ to gitignore
- bump version to 1.4.0
- add crafting table as 4th service type to plan
- add service POI routing design and implementation plan

## [1.3.0] - 2026-02-15

### Added
- integrate destination search into Route tab toolbar
- add DestinationSearch dropdown popup UI
- add DestinationSearch module with data collection
- expose CAPITAL_CITIES and add destination search localization keys

### Fixed
- address code review findings for destination search

### Other
- bump version to 1.3.0
- add unified destination search design and implementation plan

## [1.2.0] - 2026-02-14

### Added
- persist selected route destination across close/reopen
- add ConnectIslandNodes to fix all dungeon routing failures
- add missing zones to pathfinding graph, add routability debug
- add Midnight expansion zones to pathfinding graph
- add Midnight expansion dungeon data, filter continent entries
- add Dungeon Data section to /qrdebug output
- add Route button on Encounter Journal
- add Ctrl+Right-click routing on dungeon map pins
- add dungeon/raid picker dropdown in Route tab
- integrate dungeon entrance nodes into pathfinding graph
- add DungeonData module with runtime scanning and static fallback

### Fixed
- remove unused variable flagged by luacheck
- add Encounter Journal globals to luacheck whitelist
- correct systematic uiMapID mislabeling in ZoneAdjacency.lua
- change Kalimdor Alliance hub to Exodar, add missing adjacencies
- always connect destinations via continent routing
- connect remaining 5 unreachable dungeon zones
- cache table.sort in UI.lua to fix debug output error
- log dungeon instances missing coordinates in debug output
- hide EJ route button on boss encounter view, fix addon_loader order

### Other
- bump version to 1.2.0
- i18n: add dungeon/raid routing localization keys (10 languages)
- data: add static dungeon/raid entrance coordinates for all expansions
- add Encounter Journal API mocks for dungeon routing
- add dungeon/raid routing implementation plan
- add dungeon & raid routing design

## [1.1.0] - 2026-02-13

### Added
- add missing zones, fix route guidance for portal-connected zones
- use custom logo for addon portrait, minimap, and tooltips

### Fixed
- CI badge URL (lint.yml → ci.yml)

### Other
- bump version to 1.1.0
- add project logo to README

## [1.0.1] - 2026-02-13

### Improved
- Debug output is now markdown-formatted for direct pasting into GitHub issues
- Debug info header includes WoW version, build number, locale, and date
- Teleport list and module status use collapsible sections to keep pastes compact
- Errors and warnings promoted to their own visible section in debug output

### Added
- `/qrdebug copy` subcommand to open the Copy Debug popup directly
- "Debug info" field in bug report issue template with paste instructions
- Wago.io automated publishing in release workflow
- GitHub issue templates (bug report, feature request, new teleport)
- Pull request template
- CHANGELOG.md

## [1.0.0] - 2026-02-13

### Added
- Smart pathfinding using Dijkstra's algorithm
- Route step collapsing (merges consecutive walk/fly steps)
- Teleport detection: inventory items, toys, spells, racials, class abilities
- Cooldown tracking with route-aware scheduling
- Portal hub knowledge (all major hubs, boats, zeppelins, trams, Dreamway)
- Faction-aware routing (Alliance/Horde restrictions)
- Class-aware teleports (Mage, Druid, Monk, DK, Shaman, DH)
- TomTom waypoint integration
- Auto-destination from super-tracked quests/waypoints
- World map teleport button overlay
- Quest tracker teleport buttons
- Destination-centric teleport grouping (grid + list views)
- POI click routing (Ctrl+Right-click on world map)
- Player Housing "Teleport Home" spell support
- Minimap button with addon compartment support
- Settings panel (max cooldown filter, loading screen time, window scale)
- Availability filter (all / available / ready) with three-state cycling
- Icon button mode toggle
- Localization for 10 languages (en, de, fr, es, pt, ru, ko, zh-CN, zh-TW, it)
- Full test suite (7754 assertions, 27 test files)
- CI pipeline (luacheck + tests)
- CurseForge + Wago automated publishing

[Unreleased]: https://github.com/CybotTM/wow-quickroute/compare/v1.23.2...HEAD
[1.23.2]: https://github.com/CybotTM/wow-quickroute/compare/v1.23.1...v1.23.2
[1.23.1]: https://github.com/CybotTM/wow-quickroute/compare/v1.23.0...v1.23.1
[1.23.0]: https://github.com/CybotTM/wow-quickroute/compare/v1.22.0...v1.23.0
[1.22.0]: https://github.com/CybotTM/wow-quickroute/compare/v1.21.2...v1.22.0
[1.21.2]: https://github.com/CybotTM/wow-quickroute/compare/v1.21.1...v1.21.2
[1.21.1]: https://github.com/CybotTM/wow-quickroute/compare/v1.21.0...v1.21.1
[1.21.0]: https://github.com/CybotTM/wow-quickroute/compare/v1.20.0...v1.21.0
[1.20.0]: https://github.com/CybotTM/wow-quickroute/compare/v1.19.0...v1.20.0
[1.19.0]: https://github.com/CybotTM/wow-quickroute/compare/v1.18.5...v1.19.0
[1.18.5]: https://github.com/CybotTM/wow-quickroute/compare/v1.18.4...v1.18.5
[1.18.4]: https://github.com/CybotTM/wow-quickroute/compare/v1.18.3...v1.18.4
[1.18.3]: https://github.com/CybotTM/wow-quickroute/compare/v1.18.2...v1.18.3
[1.18.2]: https://github.com/CybotTM/wow-quickroute/compare/v1.18.1...v1.18.2
[1.18.1]: https://github.com/CybotTM/wow-quickroute/compare/v1.18.0...v1.18.1
[1.18.0]: https://github.com/CybotTM/wow-quickroute/compare/v1.17.0...v1.18.0
[1.17.0]: https://github.com/CybotTM/wow-quickroute/compare/v1.16.0...v1.17.0
