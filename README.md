# Stash Limits

A LocalExile mod, and the small LocalExile change it needs.

- **Gem and Flask tabs:** the 500 is each tab's grid (Gem 250 × 2 cells; Flask 250 × 4, two cells a flask). The mod
  gives them up to 255 rows, the most the game's tab message carries: 63,750 gems, 31,750 flasks.
- **Special tab stacks:** a cell of the essence, fragment, delve, blight, delirium, breach (5,000 in the game), currency
  and ultimatum (10,000 for most currency) tabs holds up to 65,535, the most a stack can be (a 16-bit number on the
  wire). It only raises limits.

How the game client *draws* a number (whether 12,000 shows as "12K") is the client's own; the server can't change it.

## Why a core patch

LocalExile 0.7.3-beta fixes both limits in its own code, with nothing a mod can change: the 5,000 is a compile-time
constant and the currency limits are private. [core-patch/stash-limit-hooks.patch](core-patch/stash-limit-hooks.patch)
adds two mod hooks to the Gateway, with tests:

- `GameEvents.StashStackLimit` (`Func<byte tabType, uint itemType, ushort limit, ushort>`): consulted by
  `StashRules.MaxStack` for every slotted tab.
- `GameEvents.StashTabGrid` (`Func<byte tabType, (byte Width, byte Height), (byte Width, byte Height)>`): consulted by
  `AccountStash.GridOf`, which every tab's grid now goes through (cached until a subscriber changes).

It could go upstream as it is.

## Installing

1. **The patched Gateway.** Close LocalExile, then:

   ```powershell
   & 'D:\Games\LocalExile\My Mods\StashLimits\core-patch\install-core-patches.ps1' -LocalExile D:\Games\LocalExile\LocalExile
   ```

   It checks out the release's own commit of LocalExile (from `release.json`), applies the patch, builds the Gateway as
   a release does and replaces `app\GameServer.Gateway.dll` and `.pdb`, keeping the originals in
   `app-original-<version>\`. **Run it again after every LocalExile update:** an update brings an unpatched Gateway,
   and the mod then fails to compile (the Gateway log says so). `-Restore` takes the patch out again.

   The script is the same in each of Pyrolyzed's mods that needs a change in LocalExile
   ([Genesis 3.27](https://github.com/Pyrolyzed/localexile-genesis-327),
   [Pack Scaling](https://github.com/Pyrolyzed/localexile-pack-scaling),
   [Experience Multiplier](https://github.com/Pyrolyzed/localexile-experience-multiplier)). It keeps the patch of every
   mod installed with it in `<LocalExile>\core-patches\` and builds with all of them, so installing one mod's patch
   never takes another's out; after an update one run builds everything they change.
2. **The mod.** Waypoint → **My Mods** → ⋮ → **Install from folder…** → `mods/stashlimits`, or copy `mod.json`,
   `settings.json` and `Server/` into `Mods/Binaries/stashlimits/`.

The Gateway log then says `loaded stashlimits`. Re-enter an area (or relog) for the client to be sent the bigger tabs.

## Settings (Waypoint)

| Setting | Default | What it does |
|---|---|---|
| `gemTabRows` | 255 | Gem tab rows, 250 gems each (game: 2). |
| `flaskTabRows` | 255 | Flask tab rows; two rows hold 250 flasks (game: 4). |
| `stackLimit` | 65,535 | How many of one item a special tab's cell holds. Only raises: lifeforce's 50,000 stays unless this is higher. |
| `currencyTab` | on | Also the Currency and Ultimatum tabs. |

## Removing it

Nothing is lost. A stack above the game's limit is kept as it is; nothing more goes onto it. A gem or flask in a
row the game's grid lacks is moved to a normal tab with room the next time the stash loads, and stays saved where it is
if none has room.

## License

Public domain, under the [Unlicense](LICENSE), except `core-patch/*.patch`: they change LocalExile's source, so they
stay under LocalExile's GPL-2.0 license.
