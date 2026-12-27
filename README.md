<p align="center"><img src="docs/icon.png" width="112" alt="Tuck app icon: a note in a stitched denim pocket"></p>

# Tuck

Tuck is a small Mac menu bar app for text you want to keep for a few minutes or a few days. Select something in any app, tap Shift twice, and it's saved with where it came from. Tap Shift twice again when you need it, and Return pastes it into the app you're in.

It's handy for collecting pieces of a prompt, a review or a message from several places without switching windows.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/panel-dark.png">
  <img src="docs/panel-light.png" width="620" alt="The Tuck panel: a search field above a list of saved items, with one item highlighted by a stitched outline">
</picture>

## What it does

- **Saves selected text** from other apps, with the app name, window title and, in browsers, the page link.
- **Holds notes and to-dos.** Type in the panel and press Return. Tick items off when you're done.
- **Pastes back** into the app you were using. Pick several items and they paste together, each labelled with its source.
- **Handles Arabic.** Right-to-left text is laid out properly, and search treats spellings such as أ and ا as the same letter.
- **Keeps a Markdown copy** of your open items, so scripts and coding agents can read them.

## Shortcuts

| Keys | What happens |
| --- | --- |
| Left Shift twice | Saves the selected text. With nothing selected, opens the panel |
| Right Shift twice | Always opens the panel |
| ↓ ↑ | Pick an item. Hold Shift to pick several |
| Return | Pastes the picked items, or saves what you typed as a note |
| ⌘C ⌘D ⌘E ⌘⌫ | Copy, mark done, edit, delete |
| ⌘Z | Undo a delete |
| Tab | Switch between open and done |
| Esc | Clear the search, then close |

## Install

You need macOS 26 or later and Xcode 26. There is no prebuilt download.

```sh
git clone https://github.com/moaz-mostafa23/tuck.git
cd tuck
./scripts/install.sh
open ~/Applications/Tuck.app
```

The script builds the app, signs it with your first code signing identity and puts it in `~/Applications`. Without an identity it uses an ad-hoc signature, and macOS will ask for permission again after each build.

On first launch, turn on Tuck in System Settings > Privacy & Security > Accessibility. To start it with your Mac, choose **Open at Login** from its menu bar menu.

## How it works

1. **Noticing the double tap.** Tuck watches for Shift going down and up in any app. Another key, a click or a slow tap cancels it, so typing capitals doesn't set it off. It ignores which other keys you press and stores none of them.
2. **Reading the selection.** It asks the app in front for its selected text through the macOS Accessibility API. Some apps, mostly web-based ones, don't answer. For those it presses ⌘C, reads the result and puts your clipboard back.
3. **Finding the source.** The same API gives the window title and, in browsers, the page address.
4. **Pasting back.** The panel floats without becoming the active app, so your cursor stays where it was. Return closes the panel, puts the text on the clipboard and presses ⌘V.

## Privacy

Tuck makes no network requests. It skips password fields, and everything stays in `~/.tuck`, readable only by your user account:

- `items.json`: all items.
- `inbox.md`: a read-only copy of the open ones.

The files aren't encrypted, so don't use Tuck for secrets.

## Development

```sh
swift test             # logic and keyboard tests
./scripts/selftest.sh  # real capture and paste in TextEdit and Chrome, about 20 seconds
```

| Folder | What's in it |
| --- | --- |
| `Sources/TuckCore` | Items, storage, search and double-tap detection, with no UI |
| `Sources/Tuck` | The menu bar app: Shift monitor, selection reader and panel |
| `scripts` | Install, icon drawing and the self test |

The self test drives real apps, so keep your hands off the keyboard while it runs. It uses scratch files, not your saved items.

## License

[MIT](LICENSE)
