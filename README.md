# Nordic Interface

A Skyrim-inspired UI overhaul for The Elder Scrolls III: Morrowind.

![Version](https://img.shields.io/badge/version-0.9.0_alpha-555555)
![OpenMW](https://img.shields.io/badge/OpenMW-0.51.0-555555)
![Status](https://img.shields.io/badge/status-in_development-555555)

[Download](https://github.com/roxas458/Nordic-Interface/archive/refs/heads/main.zip) · [Changelog](CHANGELOG.md) · [Report an issue](https://github.com/roxas458/Nordic-Interface/issues)

## Overview

Nordic Interface brings the minimalist visual language of Skyrim to Morrowind while preserving its original gameplay, world and mechanics. Built with Lua and MyGUI, the mod runs on OpenMW without requiring a custom engine build.

## Features

- Minimalist HUD with a dynamic compass and redesigned attribute bars.
- Contextual interaction prompts and ambient NPC subtitles.
- List-based inventory and magic menus with favorites.
- Redesigned dialogue windows and quest journal.
- Quest notifications and tracking for supported locations.
- Experimental barter and container browser.
- Restyled world and local maps with a navigation atlas and custom waypoints.

## Installation

**Requirements:** OpenMW 0.51.0 and a working installation of Morrowind.

1. [Download the mod](https://github.com/roxas458/Nordic-Interface/archive/refs/heads/main.zip) and extract the archive.
2. Open OpenMW Launcher and navigate to **Data Files → Data Directories**.
3. Add the extracted directory containing `NordicInterface.omwscripts`. Remove any older Nordic Interface directories.
4. In **Content Files**, enable `NordicInterface.omwscripts`.
5. Launch the game.

To uninstall, disable the plugin and remove its data directory from the launcher. MyGUI overrides remain active while the directory is registered.

## Development status

Nordic Interface is currently in alpha. Use a separate test save and expect incomplete features or visual issues.

- Item previews are currently 2D.
- Purchases, sales and item transfers still use native menus.
- Quest compass markers require explicit location mappings.
- The navigation atlas is schematic rather than a 3D terrain map.
- Recent features require further in-game testing.

See the [changelog](CHANGELOG.md) for development history.

## License and credits

Original Nordic Interface material is licensed under the [MIT License](LICENSE). OpenMW-derived MyGUI resources retain their applicable GPLv3 terms. See [Third-party notices](THIRD_PARTY_NOTICES.md) for attribution and licensing details.

Nordic Interface is an independent fan project and is not affiliated with Bethesda or the OpenMW team. No original Morrowind or Skyrim game assets are included.
