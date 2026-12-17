# Nordic Interface

A Skyrim-inspired interface overhaul for The Elder Scrolls III: Morrowind, powered by OpenMW.

**Version:** 0.9.0 Alpha | **Target:** OpenMW 0.51.0

## Features
- Nordic HUD, compass, interaction prompts and ambient subtitles.
- List-based inventory and spell menus, favorites and quest journal.
- Restyled native dialogue and map layouts.
- Navigation atlas with persistent custom waypoints.
- Experimental read-only barter and container browser.

## Installation
1. [Download the current source ZIP](https://github.com/roxas458/Nordic-Interface/archive/refs/heads/main.zip) and extract it into a separate directory.
2. In OpenMW Launcher, open Data Files → Data Directories and add the directory containing `NordicInterface.omwscripts`. Remove older Nordic Interface directories.
3. Enable `NordicInterface.omwscripts` in Content Files.
4. Launch OpenMW 0.51.0 and use a separate test save.

To fully disable the mod, remove its data directory too: MyGUI overrides load independently of the script checkbox.

## Limitations
True 3D item previews are not implemented. Barter and item transfers use the native interface. Quest compass markers require explicit coordinate mappings. The atlas is a schematic view, not a 3D world map. Later features have been tested with mock APIs, not verified in the actual game.

## Русский

Nordic Interface — переработка интерфейса Morrowind в стилистике Skyrim для OpenMW 0.51.0. Установите папку мода через Data Directories и включите NordicInterface.omwscripts в Content Files. Используйте отдельное тестовое сохранение. Для полного отключения удалите также каталог данных мода. Подробности: [README.ru.txt](README.ru.txt).

## Credits and licensing
Independent fan project. Not affiliated with Bethesda or the OpenMW team. No original Skyrim or Morrowind game assets are bundled. Native MyGUI layout adaptations are based on OpenMW 0.51.0; see [third-party notices](THIRD_PARTY_NOTICES.md). The root [MIT license](LICENSE) applies to original Nordic Interface material only; OpenMW-derived MyGUI resources retain their applicable GPL terms.
