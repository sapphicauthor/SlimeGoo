# How to use SlimeGoo

## Install

1. Download **SlimeGoo.dmg** from the Releases page and open it.
2. Drag the slime onto the **Applications** folder.
3. Open SlimeGoo from Applications or Spotlight. The slime appears in your menu bar.

> **If macOS says it can't verify SlimeGoo:** open **System Settings → Privacy & Security**, scroll down, and click **Open Anyway**. You only need to do this once.

## Use

Click the slime in the menu bar to open its panel.

- **Checkboxes** (the little slimes) choose what gets cleaned. A filled slime means on. Everything starts off.
- **🗑** next to an item cleans it right away.
- **Clean now** cleans every checked item.
- **Open at login** starts SlimeGoo when you log in. macOS may ask you to allow it once.

Checked items also clean automatically when SlimeGoo starts, every hour, and when free space drops below 10 GB.

Big items (100 MB or more) go to the Trash instead of being deleted. When that happens, the panel tells you how much is waiting there. Empty the Trash to free that space.

## What each checkbox cleans

| Checkbox | What it removes | Why that's safe |
|---|---|---|
| **Wallpaper videos** | Aerial videos macOS downloaded for the wallpaper and screen saver (often 10+ GB) | macOS downloads them again if you pick an aerial. SlimeGoo pauses while an aerial is selected, so it never fights macOS. |
| **Developer caches** | Download caches from Homebrew, npm, Yarn, Bun, pip, uv, Go, zig and cargo that haven't been used for 30+ days | These are copies of downloads. Tools fetch them again when needed. |
| **App caches** | Cache folders of apps that aren't running and haven't touched them in 3+ days, plus cache folders left behind by apps you've deleted | Apps rebuild their caches. For deleted apps, only the cache folders go; their other data stays. Apple's caches are skipped. |
| **Old logs** | Log files in your Library older than 30 days | Logs are records, not data apps need. |

## What you could lose

**Use SlimeGoo at your own risk.** Anything 100 MB or larger goes to the Trash, so you can open the Trash and choose **Put Back** if you change your mind. It keeps using space until you empty the Trash. Anything smaller is deleted for good and can't be undone. (Homebrew deletes its own old downloads directly, so those don't go to the Trash.)

SlimeGoo only removes data that is meant to come back on its own, but "comes back" has costs:

- **Wallpaper videos:** aerial wallpapers and screen savers need the internet to download again, which can be 10+ GB.
- **Developer caches:** the next install of a removed package is slower, and fails if you're offline. Deleting a cache by hand from the review list skips the 30-day rule.
- **App caches:** apps may open slower once while they rebuild. Some apps keep things in their cache that they'll need to download again, like offline music, maps, or previews. If you reinstall a deleted app, it starts with an empty cache.
- **Old logs:** removed logs can't be recovered. If you need them for troubleshooting or a support request, leave this unchecked.

SlimeGoo has only been tested on macOS 27.2.1. It can't tell every app's habits apart. For example, an app installed somewhere Spotlight doesn't index may look deleted, so its caches would be cleared. Everything starts unchecked, and nothing is deleted until you check a box. If a checkbox makes you unsure, leave it off.

SlimeGoo is provided as is, without warranty of any kind. See the [MIT License](../LICENSE).

## Stop aerial videos from downloading

If your screen saver is an aerial, macOS keeps downloading the videos, sometimes 10 GB within minutes. SlimeGoo shows these steps in its panel whenever that's happening:

1. Click **Open Settings** in SlimeGoo. It opens **System Settings → Wallpaper**.
2. Click the **Screen Saver…** button.
3. Under **Screen Savers**, pick **Hello** or **Drift**. Any choice that isn't an aerial video works.

SlimeGoo notices the change within a couple of seconds and clears the videos, if **Wallpaper videos** is checked. It can't flip this setting for you, because that would mean editing Apple's private settings files.

## For developers

The **Developer caches** box removes **download caches only**:

| Removed | Never touched |
|---|---|
| `~/.npm/_cacache`, `~/.npm/_npx/*`, Yarn and Bun caches | `node_modules`, global npm packages |
| `~/.cache/uv`, pip caches | virtual environments, uv-installed Pythons and tools |
| `~/.cache/zig`, Go build cache | your projects and build output |
| `~/.cargo/registry/cache` | Rust toolchains and installed crates |
| Old Homebrew downloads and versions (`brew cleanup --prune=30`) | installed formulae and casks |

Automatic cleaning only removes caches unused for 30+ days. The worst result is one slower install while a package downloads again. Click **›** on the row to see every cache with its size and last use, and delete any one by hand.

> macOS records when a file was last *changed*, not when it was last *read*. A cache your tool only reads from can look unused. In that case, the next install simply downloads it again.

## How it stays safe

- **No password, no admin rights.** SlimeGoo runs as you, so macOS blocks it from system files, swap, and the OS volumes.
- **A fixed list, not a scanner.** It only looks in the folders named above. It never hunts for "big files" or guesses.
- **Only data that comes back.** Your documents, photos, projects, apps and settings are never touched.
- **Nothing in use.** It skips caches of running apps and tools, anything changed in the last 10 minutes, and anything a running process is using.
- **Never closes apps, never restarts, never changes system settings.**

## Uninstall

Quit SlimeGoo from its panel, then drag it from Applications to the Trash. macOS removes its login item for you. The only thing left is a 4 KB settings file (`~/Library/Preferences/com.slimegoo.SlimeGoo.plist`), which you can delete too.

## Build from source

You only need Apple's free Command Line Tools. Xcode isn't needed.

```sh
xcode-select --install     # once, if you don't have the tools
./build.sh install         # build, copy to /Applications, and launch
./build.sh dmg             # make dist/SlimeGoo.dmg
./build.sh icon            # redraw the app icon from the slime shape
```
