# Cat Preview
![Cat Viewer demo](screenshots/gifcatt.gif)
Cat opens a movable, cat-sized WoW-style viewer titled **Cat Viewer™** with a randomly selected cat animation. The viewer and settings use WoW’s framed panel style and built-in red close buttons. Its minimap button opens settings with a left-click; right-clicking the button shows or hides a cat. You can also use `/catwindow` or `/catshow`. Use `/catstats` (alias `/catseen`) to list completed roulette results from most landed to least.

## Install

Copy the `Cat` folder into the `Interface/AddOns/` directory for your client. On Windows, this is usually under `World of Warcraft\_forever_\Interface\AddOns\` for WoW Forever or `World of Warcraft\_retail_\Interface\AddOns\` for Retail. On macOS, the corresponding folders are inside the World of Warcraft application folder. Keep `Cat.toc`, `CatGenerated.lua`, `Cat.lua`, `Bindings.xml`, `CatFrames/`, `assets/`, and `tools/` together inside the `Cat` folder.

## Settings

Use the Cat minimap button to open the settings menu. Set the maximum cat image width and height, its horizontal and vertical window offsets from screen center, and animation frame time. Choose **Browse cats** to open the cat list; click a cat to preview its animation. Turn on **Impatient mode** to change roulette odds to Common 15%, Uncommon 20%, Rare 25%, Epic 20%, and Legendary 20%. Turn on **Solo kill roulette** to show a fixed-size horizontal reel after your or your pet’s killing blow while solo. Preview it any time with **Test roulette**. Cat previews slide past the scoped center marker, slow down, and land on the winning GIF. Each result displays its rarity in a matching color. Kill roulette stays off in a party or raid.

Click **Press to set key**, then press the key or key combination you want. Backspace/Delete clears the Cat key. If a key is already assigned to another action, Cat keeps the existing binding; choose another key or clear the existing one first. You can also set the binding from the game's Keybindings menu under **Cat**.

## Add GIFs

WoW cannot read raw `.gif` files or scan folders at runtime. The editable catalog is [CatCatalog.json](CatCatalog.json); copy its top-level `template` object into the `gifs` list for a linked GIF, then fill in its `name` and direct `url`. The updater assigns rarity and asks for credit if left blank. Each GIF can also have a short `description`.

1. For a local GIF, drop it into `assets/`. For a link, add an entry to `CatCatalog.json` with a unique name and direct GIF URL, for example:

   ```json
   { "name": "examplecat", "url": "https://example.com/cat.gif", "credit": "", "description": "" }
   ```

2. Run the importer from the add-on folder:
   - On macOS, double-click `Import GIFs.command`, or run `python3 tools/convert_gifs.py assets CatFrames` in Terminal.
   - On Windows, double-click `Import GIFs.bat`. It uses the Python launcher (`py -3`) when available, then falls back to `python`. You can also run `py -3 tools\convert_gifs.py assets CatFrames` in Command Prompt or PowerShell. Install Python 3 if neither command is available.

   The updater downloads linked GIFs temporarily, converts them to WoW textures, and removes the temporary downloads afterward. Use a direct `.gif` file URL; gallery pages and sites that require sign-in will not work.
3. When importing a new GIF without a credit, the builder asks who submitted it and assigns a rarity automatically. Edit its `rarity`, `credit`, or `description` in `CatCatalog.json` whenever you like; existing values are preserved on later imports.
4. Copy the updated `Cat` folder into WoW’s `Interface/AddOns/` folder and run `/reload` or restart WoW. The GIF is then available in the random preview and roulette. Roulette rewards show the rarity, `Credit: ...`, and description when provided.

The builder keeps GIFs to 50 frames, writes atlases into `CatFrames/`, and refreshes the runtime `CatGenerated.lua` from the JSON catalog. Reward odds are Common 50%, Uncommon 35%, Rare 10%, Epic 4%, and Legendary 1%.

## Client compatibility

The TOC lists Retail interface `120107` and WoW Forever interface `16001`. Kill roulette uses WoW’s `PARTY_KILL` event rather than the restricted combat log. Interface numbers can change with future patches; if WoW marks the addon incompatible after an update, the TOC number may need updating.
