# Shelf

A lightweight, native clipboard manager for macOS built with Swift and SwiftUI. Shelf runs quietly in your menu bar, keeps track of copied text, images, and files, and lets you paste items back into any active app via a quick floating pop-up.

## Screenshots

<p align="center">
  <img src="docs/screenshots/clipboard.png" alt="Clipboard History Pop-up" width="49%" />
  <img src="docs/screenshots/color-picker.png" alt="Built-in Color Picker" width="49%" />
</p>

<details>
  <summary>More screenshots (Settings)</summary>
  <br />
  <p align="center">
    <img src="docs/screenshots/settings.png" alt="Settings Window" width="75%" />
  </p>
</details>

## Features

- **Clipboard History:** Automatically saves copied text, images, and file URLs with configurable history size and copy-promote ordering.
- **Built-in Color Picker:** Dedicated tab (`ColorPickerTabView`) with multi-format support, hue slider, and shade grid for quick color sampling and copying.
- **Instant Floating Pop-up:** Open your clipboard history or color picker anywhere using global hotkeys (default: `⌃⌘V`/`⌃⌘C`) or from the menu bar icon.
- **Dual Hotkeys:** Configure independent global shortcuts for Clipboard and Color Picker in Settings, with tab-aware switching.
- **Live Filter & Search:** Filter clipboard items on the fly and focus the search bar with `⌘F` or `/`.
- **Keyboard-First Navigation:** Move through items with `↑` / `↓`, paste with `Enter`, close the pop-up with `Esc`, delete items with `Backspace`, pin with `⌘P` / `P`, or paste directly by number (`⌘1`–`⌘0`).
- **Hover Preview & Syntax Highlighting:** Preview full text, image thumbnails, or file details on hover, with cached asynchronous syntax highlighting (Swift, Markdown, JSON, Shell, SQL) and a toggle in Settings.
- **Shortcut Hints:** Hover tooltips on pop-up actions showing keyboard shortcuts (`↩`, `⌘+P`, `⌫`).
- **Pinned Items:** Pin frequently used snippets or images so they stay at the top and survive history cleanup.
- **Content Filters:** Choose which content types (text, images, files) are saved to history.
- **Multi-language Support:** Built-in localization for English, Russian, and Ukrainian (follows system language or can be switched manually).
- **Granular Update Controls:** Separate toggles for update checks and silent auto-updates, manual checks with an explicit install action, and a one-time launch alert when auto-update is off.
- **Universal Binary:** Native support for both Apple Silicon (`arm64`) and Intel (`x86_64`) Macs.

## Requirements

- macOS 13.0 (Ventura) or later
- **Architecture:** Universal (`arm64` and `x86_64`)

## Installation

1. Download the latest `Shelf.zip` from the [Releases](https://github.com/DriZ/Shelf/releases) page.
2. Double-click `Shelf.zip` to extract `Shelf.app`.
3. Move `Shelf.app` into your `/Applications` folder.

### Opening the Unsigned App on macOS

Because Shelf is distributed without a paid Apple Developer ID certificate, macOS Gatekeeper will block it on the first launch with a warning such as *"Shelf cannot be opened because Apple cannot check it for malicious software"* or *"Shelf is damaged and can't be opened"*.

You can allow the app using either of the following methods:

#### Method 1: Terminal (Recommended)
Remove the quarantine attribute from the extracted app bundle:
```bash
xattr -cr /Applications/Shelf.app
```
After running this command, open Shelf normally from /Applications or Spotlight.

#### Method 2: System Settings (macOS Sequoia / Sonoma)
1. Try opening Shelf.app once and dismiss the warning dialog.
2. Open System Settings -> Privacy & Security.
3. Scroll down to the Security section where you will see a message about "Shelf" being blocked.
4. Click Open Anyway and confirm with Touch ID or your Mac password.

### Granting Accessibility Permission
To paste selected items automatically into active applications, Shelf requires Accessibility permission:

1. On first launch, click Open System Settings when prompted (or go to System Settings -> Privacy & Security -> Accessibility).
2. Enable the toggle next to Shelf.
> Note: If you update or replace Shelf.app manually with a new unsigned build and auto-pasting stops working, remove the old Shelf entry (-) from System Settings -> Privacy & Security -> Accessibility and re-add the updated app.

## Building from Source
1. Clone the repository:
```bash
git clone https://github.com/DriZ/Shelf.git
cd Shelf
```
2. Open Shelf.xcodeproj in Xcode.
3. Select the Shelf scheme and build (⌘B) or run (⌘R).

## License
MIT License. See LICENSE for details.
