# Install Grow a Pirate Ship with the Studio Command Bar (no Rojo)

1. Open Roblox Studio and create a new **Baseplate**.
2. Open the command bar: **View** tab > **Command Bar**. It appears at the bottom.
3. Open `00-ALL-IN-ONE.lua`, select all (Ctrl+A), copy it, paste it into the Command Bar,
   and press **Enter**. The Output window (View > Output) should print one "Created ..."
   line per script, then "Grow a Pirate Ship installed!".
   - If the paste is too big or nothing happens, run the numbered files **01 to 12** one at
     a time in order instead. Each prints a "Created ..." line.
4. **File > Save to Roblox** (or Publish), then **Home > Game Settings > Security** and
   turn on **Enable Studio Access to API Services** so saving works.
5. Press **Play**. The islands, ships and UI build themselves.

Re-running a step replaces that script, so it's safe to paste again after an update.

## Where things go (to check in the Explorer)
- ReplicatedStorage > Shared > Config, Format (ModuleScripts)
- ServerScriptService > Server > Main (Script), Services > 7 ModuleScripts
- StarterPlayer > StarterPlayerScripts > Client > Main (LocalScript), UI (ModuleScript)

## Turn on the Robux shop
In the Creator Dashboard, open your game > Monetization. Create the passes and products,
then open **ReplicatedStorage > Shared > Config** and paste each ID where it says `Id = 0`.
