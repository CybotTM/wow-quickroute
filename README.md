<p align="center">
  <img src="images/logo.png" alt="QuickRoute" width="200">
</p>

<h1 align="center">QuickRoute</h1>

![WoW 12.1](https://img.shields.io/badge/WoW-12.1%20Retail-148EFF)
![Lua](https://img.shields.io/badge/Lua-5.1-2C2D72?logo=lua&logoColor=white)
![Tests](https://img.shields.io/badge/tests-Lua%205.1%20%2B%20Python-brightgreen)
[![CI](https://github.com/CybotTM/wow-quickroute/actions/workflows/ci.yml/badge.svg)](https://github.com/CybotTM/wow-quickroute/actions/workflows/ci.yml)
![License](https://img.shields.io/github/license/CybotTM/wow-quickroute)

A World of Warcraft addon that estimates fast travel routes to map points, quest destinations and dungeon entrances using known teleports, portals and transport connections.

Routes depend on recorded connections, character access and estimated travel times. QuickRoute includes an attributed retail destination catalogue and phase/unlock checks. Terrain, dynamic NPCs and unreported game state can still limit a route. See the [review and coverage report](docs/REVIEW-2026-09-05.md) for verified behavior and coverage limits.

## What it does for you

- Get to a map pin, a quest objective, a dungeon entrance or a vendor, in steps this character can take.
- Paste a section of a community guide and run it as a trip.
- Find a destination by name when you do not know where it is.
- Refuse a step you cannot use and keep the destination.
- Be told which kind of problem stopped a route, rather than one message for every case.

The distribution listing text lives in [docs/CURSEFORGE-LISTING.md](docs/CURSEFORGE-LISTING.md).

## Features

- **Smart Pathfinding:** Uses Dijkstra's algorithm to find the lowest estimated travel time in the known graph
- **Route Step Collapsing:** Merges consecutive walk/fly steps into readable directions
- **Teleport Detection:** Scans your inventory, toys, and spells for available teleports
- **Cooldown Tracking:** Considers teleport cooldowns when calculating routes
- **Portal Knowledge:** Includes major portal hubs and recorded transport connections
- **Faction-Aware:** Respects Alliance/Horde restrictions for portals and items
- **Class-Aware:** Includes class-specific teleports (Mage, Druid, Monk, DK, Shaman, DH)
- **Dungeon Teleports:** Mythic+ and attunement teleports route to the dungeon entrance
- **Flight Paths:** Flight masters you have discovered are part of the route graph
- **TomTom Integration:** Automatically detects TomTom waypoints
- **Auto-Destination:** Automatically routes to super-tracked quests/waypoints
- **World Map Teleport Button & Flyout:** Circular 32×32 button on the world map opening a Top-5 nearby teleports & zone-route flyout (`Right-click` toggles QuickRoute)
- **Quest Tracker Buttons:** Teleport buttons next to tracked quests (default: super-tracked quest only; configurable to All or Off)
- **Destination Grouping:** Group teleports by destination in the standalone Teleport Atlas (`Tiles`, `Table`, and `Journal` views, Favorites, Hero's Path filter, and Pin toggle)
- **POI Click Routing:** Optional modifier+Right-click on the world map to route to any location (default: `Off`; opt-in `Shift`, `Alt`, or `Ctrl` + Right-click in Settings)
- **Native Context Menus:** Right-click Blizzard Quest Tracker, Quest Log, Party/Raid units, and Premade Group entries to route with QuickRoute (configurable in Settings)
- **Keybindings:** Bindable actions under QuickRoute in WoW Key Bindings (Open Wayfinder, Toggle Teleport Atlas, Toggle Live Travel Strip, Use/Advance Next Route Step)
- **Configurable Settings:** Default route display (Live Travel Strip / Route Details Drawer), max cooldown filter, loading screen time, window scale, and per-integration Blizzard UI toggles
- **Multi-Destination Trips:** Paste up to 20 waypoints or import active TomTom points; optimize the entire estimated visit order or follow input order; resume saved trips after login
- **Currency Vendors:** Search the included retail vendor catalogue, the Trading Posts (for Trader's Tender) and your character’s merchant observations for a selected currency. Clicking a currency in the character window's Currency tab adds **QuickRoute to vendor** to its options popup when a vendor that accepts it is known (when none is known, **QuickRoute to seller** routes to a merchant you have seen selling the currency, or to an NPC QuickRoute lists for it, such as Orin Straylight for the Nebulous Voidcore); for a Shard of Dundun it reads **QuickRoute to Abundance** and routes to the place of abundance that is active now
- **Quest Discovery:** Search thousands of attributed quest-giver and NPC locations; use live client coordinates for objectives and turn-ins
- **Zone Phases:** Route through seven Zidormi regions with explicit phase changes and visible controls for unknown states
- **Travel Choices:** Discovered Mole Machine stops, selectable engineering destinations, faction garrisons, and observed camp/house locations
- **Access Checks:** Known quest, level, class, faction, reputation and other requirements gate sourced travel connections
- **Automatic Hearth Destination:** Recognize known inns from the client's localized bind name, even before the first use. Morgenluft defaults to its current Midnight version. Observed bindings always take precedence over catalogue approximations and defaults.
- **Acquisition Help:** Click a missing teleport item for its ATT details, or open QuickRoute's source help with requirements and a route when a source position is known
- **Refuse a Step:** A step you cannot use gets an **x** button (tooltip: "Cannot use"). QuickRoute keeps the destination, drops that connection for this route and looks for another way; right-clicking Refresh takes your refusals back
- **Says Why It Failed:** A route that cannot be produced names its reason — position not available yet, something this character does not have, a refused step, or no known connection — because those need different responses from you
- **Bounded Search:** A route for the route panel, a map click, the waypoint command, a dungeon group offer, or another addon through `QuickRouteAPI` is searched in budgeted slices across frames instead of holding the client. Requests from different sources queue rather than cancel each other; a new request from the same source — a second map click, a second request from an addon under the same `owner` — replaces the earlier one. Requests from other addons, and requests without an `owner`, are not replaced. A trip comparison and the quest-tracker buttons start one calculation per frame, which bounds how many run at once rather than what one of them costs. Finding the nearest auction house, bank, void storage or crafting table, or the nearest giver of a quest, still calculates a route for every candidate within the same frame; the currency-vendor search tries one candidate per frame
- **Dungeon Group Offer:** Accepting a group invitation offers the way to that dungeon's entrance, and suspends the trip you were on rather than replacing it
- **For Other Addons:** `QuickRouteAPI` is a versioned contract another addon can ask for a route through, without taking over your arrow (see below)

## Screenshots

Current addon controls rendered with an explicit simulated character:

| Route Drawer | Teleport Atlas | Wayfinder |
|:------------:|:--------------:|:---------:|
| ![Route Drawer](screenshots/route-panel.webp) | ![Teleport Atlas](screenshots/teleport-panel.webp) | ![Wayfinder](screenshots/destination-search.webp) |

| Live Travel Strip | World Map Flyout |
|:-----------------:|:----------------:|
| ![Live Travel Strip](screenshots/route-tracker.webp) | ![World Map Flyout](screenshots/world-map-flyout.webp) |

![Route with Quest Tracker](screenshots/quest-teleport.webp)

Settings branding fills the native header region above the divider:

![Settings Panel](screenshots/settings-player-review.webp)

The [screenshot fidelity review](docs/SCREENSHOT-REVIEW-2026-09-07.md) documents the renderer corrections, native Settings color measurement, scene fixtures and verification limits.

The trip example has completed its first stop and shows the computed next leg. The Uldum example targets the past version of the zone while the character is assumed to be in the present, so its route includes speaking to Zidormi.

| Trip planner | Zone phases |
|:------------:|:-----------:|
| ![Trip planner](screenshots/multi-route-review.webp) | ![Zone phases](screenshots/zone-phases-review.webp) |

[Compare the same Uldum destination when already in the past phase](screenshots/zone-phases-past-review.webp).

## Installation

Every release goes to all three at once, from the same build.

| Source | |
|---|---|
| CurseForge | [QuickRoute](https://www.curseforge.com/wow/addons/quickroute) — or search "QuickRoute" in the CurseForge app or WoWUp |
| Wago | [QuickRoute](https://addons.wago.io/addons/quickroute) — or in the WagoApp |
| GitHub | [Latest release](https://github.com/CybotTM/wow-quickroute/releases/latest) |

An addon manager keeps QuickRoute current on its own, which matters here: the addon declares the game version it was built for, and WoW skips an addon whose declared version is behind the live patch unless "Load out of date AddOns" is ticked.

### Manual installation
1. Download `QuickRoute-<version>.zip` from the [latest release](https://github.com/CybotTM/wow-quickroute/releases/latest)
2. Extract into `World of Warcraft\_retail_\Interface\AddOns\` so the folder is named `QuickRoute`
3. Restart WoW or `/reload`

## Usage

### Slash Commands
- `/qr` or `/quickroute` - Toggle QuickRoute (Live Travel Strip or Route Details Drawer)
- `/qr to [place]` - Open Wayfinder destination search (or route directly to `<place>`)
- `/qr atlas` / `/qr tp` / `/qr teleports` - Toggle the standalone Teleport Atlas
- `/qr compact` / `/qr strip` - Switch to the Live Travel Strip
- `/qr window` / `/qr drawer` - Switch to the parchment Route Details Drawer
- `/qr show` / `/qr hide` - Show or hide the route view
- `/qr settings` / `/qr options` / `/qr config` - Open settings panel
- `/qr minimap` - Toggle minimap button
- `/qr ah` / `/qr bank` / `/qr void` / `/qr craft` - Route to the nearest auction house, bank, void storage or crafting table
- `/qr currency <ID or exact localized name>` - Route to the fastest known vendor accepting that currency
- `/qr quest <questID> [target|giver]` - Route to the live quest target/turn-in or a known quest giver
- `/qr phases` - Inspect detected phases and set session assumptions (or route to Zidormi)
- `/qr multi` or `/qrmulti` - Open the trip planner; paste `/way #mapID x y` lines with coordinates from 0 to 100
- `/qrmulti tomtom` / `/qrmulti next` / `/qrmulti clear` - Import active TomTom destinations, mark a stop reached, or clear the trip
- `/qrhelp` - Show user-facing commands
- `/qr dev` - Show developer & diagnostic tools (`/qr debug`, `/qr priority`, `/qr autowaypoint`, `/qrdiag`, `/qrdata`, `/qrsurvey`, `/qrwp`, `/qrpath`, `/qrverifymap`, `/qrdebug`, `/qrscreenshot [all|route|teleport|search|settings]`, `/qrextract`, `/qrscan`, `/qrgraph`, `/qrzone`, `/qrdebugpath`, `/qrtest graph`)
- `/qrinv` - Toggle Teleport Atlas
- `/qrcd` - Show teleport cooldowns
- `/qrdungeons` - Open Wayfinder on the Dungeons & Raids tab

### Keybindings
Configure under **Options → Keybindings → QuickRoute**:
- **Use / Advance Next Route Step** — Casts the current teleport step (with `[nocombat]` safety) or sets the waypoint for walk/portal steps
- **Open Wayfinder** — Toggle the 4-tab spotlight destination search
- **Toggle Teleport Atlas** — Toggle the standalone War Table Teleport Atlas
- **Toggle Live Travel Strip** — Toggle the compact Live Travel Strip HUD

### How to Use
1. Set a waypoint on your map, track a quest, or open **Wayfinder** (`/qr to`)
2. Press `/qr` to show the **Live Travel Strip** (default compact HUD beside the objective tracker) or switch to the parchment **Route Details Drawer**
3. Follow the step-by-step instructions with one-click action buttons

The **Live Travel Strip** shows the current step with its action button, a one-line preview of the next step (`-> next (+N)`), and conditional banners for Multi-Stop trips, Zidormi past timelines, or active detours. Its expand icon opens the parchment **Route Details Drawer**, which has a clickable Wayfinder header bar, a Hero Card with estimated time and primary actions (**Use**, **Set Pin**, **x** to refuse a step), and the full scrollable step timeline grouped by continent. The utility bar holds **Refresh**, **Compact**/**Strip**, and **More** (Wayfinder, Teleport Atlas, Multi-route, Currency vendors, Zone phases, and debug copies). Both the strip and the drawer remember their screen positions independently.

In the standalone **Teleport Atlas** (`/qr atlas` or `/qr tp`), switch between **Tiles**, **Table**, and **Journal** views, filter by **Owned**, **Uncollected**, or **All**, use live search, mark **Favorites** (right-click any owned teleport), filter **Hero's Path** spells, or **Pin** the window open after casting. **Left-click a missing item** to open its source details in ALL THE THINGS (ATT), or QuickRoute's acquisition help if ATT is unavailable. **Right-click**, or click **How to obtain** in Table view, to open QuickRoute's help directly (requirements, ATT preview, copyable Wowhead link, and a route button when a source position is known). Account-wide toy ownership does not make that toy usable by every race, class or profession.

Trips support up to 20 stops and persist per character. Up to ten stops use an exact shortest-order solver for the estimated reusable-route matrix; larger lists use a bounded optimization heuristic. The matrix keeps a teleport whose catalogue record states a cooldown of zero, because that one is available for every leg; a teleport with a cooldown, or with none recorded, stays out of it. The matrix uses the phase/access state available during comparison. Each executable leg is recalculated from your actual position and available teleports. Confirm a reached stop to continue. Random landings are not presented as exact teleport destinations.

A missing route means the addon lacks a usable recorded connection or required state; it does not prove the destination is inaccessible in the game. Known hearth inns are resolved automatically from their localized name. Morgenluft uses the current Midnight inn as its default; an observed arrival or binding overrides it, including a binding in the legacy area. Other unknown or ambiguous inns require an observed arrival or binding. Catalogue coordinates approximate the inn, not the precise landing; [coverage and sources](docs/data/hearthstone-locations.md) describe the limits. Housing destinations require owned-house identity and an observed neighborhood plot position. Phase assumptions never change your character’s actual phase or mark an unperformed Zidormi conversation complete.

## For addon authors

`QuickRouteAPI` is a global table another addon can use to ask QuickRoute for a
route. It is versioned: `QuickRouteAPI:GetVersion()` returns the contract version
this build implements.

```lua
local handle = QuickRouteAPI:CalculateRoute(
    { mapID = 84, x = 0.5, y = 0.6, title = "Stormwind", role = "objective", owner = "MyAddon" },
    function(route, failure)
        if not route then
            print("no route:", failure.reason, failure.retryable)
            return
        end
        print(route.totalTime, #route.steps)
    end
)
-- Later, if the answer is no longer wanted:
QuickRouteAPI:Cancel(handle)
```

What the contract guarantees:

- For every request that returns a handle, the callback receives either a
  route or a named failure, never silence. A request superseded by a newer one
  is told so. A malformed request returns no handle and the failure
  `invalid_request`, and its callback is not called.
- `owner` is optional: a non-empty string, usually your addon's name. A new
  request with an owner replaces that owner's earlier request, which is told
  `superseded`. It never replaces another owner's request. Requests without an
  owner run independently and end only with their answer or with `Cancel`.
  Contract version 2 introduced this; in version 1 any addon's request
  replaced any other's.
- One route is calculated at a time, and every waiting request delays the
  player's own. At most `QuickRouteAPI.MAX_PENDING` (8) requests wait at once.
  Past that, the request still returns a handle, and its callback receives the
  retryable failure `busy` on the next frame. A request from an owner that
  already has one waiting is
  always taken, because it replaces that one. An addon that asks often should
  pass an `owner` or `Cancel` the requests it no longer needs.
- The result is a detached copy. Only the fields the contract names cross the
  boundary, so an internal rename cannot break a consumer.
- `route.assumptions` states what the estimate rests on: which maps have unknown
  movement eligibility, whether a flight time is a distance heuristic, and which
  legs land on a guessed position rather than an observed one.
- Nothing in the contract sets a waypoint, moves your arrow or starts travel.

`QuickRouteAPI:RejectStep(from, to, destination)` and `AcceptStep(from, to)` are
the same refusal the "Cannot use" button makes, for a consumer that renders its
own step list. A refusal applies to the destination it was made for and is never
written to disk.

## Dependencies

**Optional:**
- [TomTom](https://www.curseforge.com/wow/addons/tomtom) (for waypoint integration)
- [ALL THE THINGS](https://github.com/ATTWoWAddon/AllTheThings) (for missing-item source details; QuickRoute also works without it)

## Supported Teleports

### Items & Toys
- Hearthstones (regular, Dalaran, Garrison)
- Kirin Tor Rings (all variants)
- Tabards (Argent Crusader's, Tol Barad)
- Engineering devices (Wormhole Generators, Dimensional Rippers)
- Various toys (Direbrew's Remote, Tome of Town Portal, etc.)

### Class Spells
- **Mage:** Recorded city teleports, including Shattrath, Dalaran, Valdrakken and Dornogal
- **Druid:** Teleport: Moonglade, Dreamwalk
- **Monk:** Zen Pilgrimage
- **Death Knight:** Death Gate
- **Shaman:** Astral Recall
- **Demon Hunter:** Fel Retreat

### Portals
- Major hubs: Stormwind, Orgrimmar, Dalaran, Oribos, Valdrakken, Dornogal
- Boats, zeppelins, trams
- Druid Dreamway network

## Development

### Linting
```bash
# Install luacheck (requires LuaRocks)
luarocks install luacheck

# Run linter
./scripts/lint.sh
# or
luacheck QuickRoute/ --config .luacheckrc
```

### Important: WoW uses Lua 5.1
- No `goto` statements (added in Lua 5.2)
- No bitwise operators like `&`, `|` (use `bit.band`, `bit.bor`)
- No `//` floor division (use `math.floor`)

### CI
GitHub Actions automatically runs luacheck and syntax validation on PRs.

## License

MIT License - See LICENSE file for details.

Adapted destination and transport data retain their upstream notices: [Mapzeroth](QuickRoute/ThirdParty/Mapzeroth-NOTICE.md) and [AllTheThings](QuickRoute/Licenses/AllTheThings-MIT.txt). The [catalogue source manifest](QuickRoute/Data/DestinationCatalog.sources.txt) pins the input revision and file hashes. Regenerate with `python3 scripts/generate_destination_catalog.py --help`; upstream Lua is parsed as data and never executed.

## Author

Sebastian Mendel
