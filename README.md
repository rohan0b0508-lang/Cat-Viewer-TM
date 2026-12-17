# Cat Viewer™
![Cat Viewer demo](screenshots/gifcatt.gif)
This is a wow add-on for keeping your levelling fun in wow with cats and gambling. You can open the settings from the minimap or use `/catwindow` and `/catshow`. See your roulette totals with `/catstats`.

## Install

Copy the whole `Cat` folder into your `Interface/AddOns/` directory (`_retail_` for Retail or `_forever_` for WoW Forever).

## Settings

Open settings from the minimap button to resize or move the viewer, browse cats, set a keybind, or try the roulette. **Impatient mode** raises rare-cat odds. **Solo kill roulette** awards a cat for solo kills and stays off in groups.

## Add GIFs

Drop GIFs into `assets/`, or add a direct GIF URL to [`CatCatalog.json`](CatCatalog.json). Run `Import GIFs.command` on macOS or `Import GIFs.bat` on Windows (Python 3 required). The importer will ask for missing credits, assigns rarities, and generates textures in `CatFrames/` plus `CatGenerated.lua`. Copy the updated add-on folder into WoW and reload. When using urls to import GIFS copy the GIF url directly.

Default roulette odds: Common 50%, Uncommon 35%, Rare 10%, Epic 4%, Legendary 1%. Impatient mode changes these to 15%, 20%, 25%, 20%, and 20%.

## Compatibility

The add-on lists Retail interface `120107` and WoW Forever interface `16001`. If a client update marks it incompatible, its interface number may need updating you may change this in the Cat.Toc file.
