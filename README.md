<p align="center"><img src="docs/slime.svg" width="96" alt="SlimeGoo slime"></p>

<h1 align="center">SlimeGoo</h1>

<p align="center">A tiny menu bar slime that keeps macOS “System Data” small, safely.</p>

<p align="center"><img src="docs/screenshot.png" width="360" alt="The SlimeGoo panel"></p>

## What it does

Small Macs fill up with data you never asked for: screen saver videos, download caches, old logs. SlimeGoo sits in your menu bar and clears the safe parts, at launch, every hour, and when space runs low. You choose what it cleans with four checkboxes.

## How it's safe

- **No password, ever.** It can't touch macOS, system files or swap.
- **Only data that comes back.** It removes caches and downloads that macOS or your apps rebuild on their own. Your files, apps and settings are never touched.
- **Nothing in use.** It skips anything that a running app or tool is using, or that changed recently.
- **Never closes apps, restarts your Mac, or changes system settings.**

## Use at your own risk

SlimeGoo deletes files. Anything **100 MB or larger goes to the Trash**, so you can put it back. Empty the Trash to actually free that space. Smaller items are **deleted for good**. Everything it removes is meant to be rebuilt or downloaded again, but that can mean slower first launches, extra downloads, and old logs that are gone. Nothing is deleted until you check a box, so check only what you're comfortable losing.

SlimeGoo is free software, provided as is, with no warranty ([MIT License](LICENSE)). See [what you could lose](docs/HOWTO.md#what-you-could-lose) before turning anything on.

## Small

About 1 MB installed, about 20–30 MB of memory, and no measurable CPU or battery use.

## Get it

Download **SlimeGoo.dmg** from [Releases](../../releases), open it, and drag the slime into Applications.

> Tested only on **macOS 27.2.1**. It should run on macOS 14 or later, but other versions haven't been tested.

[How to use it](docs/HOWTO.md) · [Changelog](CHANGELOG.md) · [MIT License](LICENSE)
