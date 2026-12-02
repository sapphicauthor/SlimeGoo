# Changelog

## 0.1.0 (2026-12-01)

First release. Tested on macOS 27.2.1.

- Menu bar slime that jiggles and drips on hover or click.
- Panel that opens like a blown bubble, in the system's light or dark style.
- Four slime checkboxes: **Wallpaper videos**, **Developer caches**, **App caches**, **Old logs**.
- App caches also clears cache folders left behind by apps you've deleted. Apps that are still installed keep theirs.
- Items 100 MB or larger go to the Trash, so you can put them back. Smaller items are deleted.
- Cleans checked items at launch, every hour, and when free space drops below 10 GB.
- Developer caches: automatic cleaning only removes caches unused for 30+ days. A review list lets you delete any one cache by hand.
- Pauses wallpaper cleaning while an aerial is selected, and shows step-by-step help to turn aerials off.
- Skips anything a running app or tool is using.
- Drag-to-Applications DMG. Runs on Apple silicon and Intel Macs.
- Respects Reduce Motion.
