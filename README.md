# Robot Army with Army remote

This fork of [Kyranzor's Robot Army](https://github.com/kyranf/robotarmyfactorio) adds direct squad orders for Factorio 2.1. It keeps the mod ID `robotarmy` so existing factories can use it.

## Install

1. Close Factorio. Back up your save.
2. Put `robotarmy_2.4.33.zip` in your Factorio mods folder. On Windows, use `%APPDATA%\Factorio\mods`. Keep the file zipped.
3. Start Factorio. In **Mods**, enable **Robot Army - Army Remote**. Disable **Unit Control** if installed. That optional mod takes over movement and disables Robot Army squads.
4. Load the save with this version active. If the shortcut is hidden, open the shortcut bar menu and pin **Robot Army remote**.

Use the same mod version on all multiplayer clients and the server. An update from the official mod portal can replace this fork.

## Command an army

Click **Robot Army remote** on the shortcut bar. Drag over friendly droids to select their entire squads. Shift-drag to add more squads. The panel shows the squad count, droid count and current order.

| Order | Action |
| --- | --- |
| Attack-move | Choose **Attack-move** and right-click a nest or the ground. Squads fight on the way, clear a 16-tile radius and hold there. |
| Patrol | Choose **Patrol** and right-click the first point. Shift-right-click each additional point. Squads repeat the route in numerical order. Right-click again to replace the route. |
| Follow me | Click **Follow me** to escort your character. Squads wait if you disconnect or leave their surface. |
| Hold | Click **Hold** to stop the selected squads. |
| Auto | Click **Auto** to release the selected squads to Robot Army's normal AI. |

Space patrol points farther apart than the width of the formation. For 40 droids, try 40 tiles or more. If all points fit inside the formation, the squad can reach them without moving.

Drag over empty ground to clear the selection. Press **Q** with default controls to put the remote away. Orders continue when you close the panel. Manual orders take priority over automatic hunting, merging and emergency defense. Other players on your force can give new orders to the same squads.

## Radar coverage

Squads patrol, fight and pack survivors outside radar coverage. Droids provide short-range visibility on your map while deployed. When they leave or pack up, the area can go dark again. Construction bots need construction coverage and storage to collect packed droids.

## Recover droids

- **Pick up** puts the selected squads in your inventory on the same surface. Droids that do not fit stay deployed.
- **Mark for bots** packs the selected squads into items at their current positions. Construction bots collect the items when they have coverage and storage space.
- Select **Mark survivors after attack-move** before giving an attack order to pack the survivors automatically. The order keeps this setting when you close the remote.
- Drag an unfiltered red deconstruction planner over droids on **Hold**, including squads that finished an attack. Only droids inside the rectangle get packed. The planner still marks buildings and other objects as usual.

Packing preserves quality and remaining health. Canceling a collection job leaves the packed item on the ground. Place the item again to deploy the droid.

## Emergency defense

Automatic squads respond to building losses on their own surface. While a squad responds or returns to its post, it ignores further alarms. This protects the original orders. Use the Army remote to take control during an alarm.

## Regression tests

Run `powershell -File tests/run.ps1` on Windows with Factorio 2.1 installed. The runner creates a temporary map and mod folder. It uses a simulated player for the follow test. Add `-NoRadar` to disable the test droids' own radar in the temporary copy and check that the arena stays outside live radar coverage.

## Description
A mod to add robot troop units and associated support buildings and items to produce and control them. Will allow the users to automate warfare against the Biters or other players if you are using a PvP scenario.

Please see specific info about this mod's content [on the GitHub Wiki page](https://github.com/kyranf/robotarmyfactorio/wiki)

The Factorio Forums thread can be found here: [Forum link](https://forums.factorio.com/viewtopic.php?f=97&t=23543)

Mod portal link here: [Mod Portal](https://mods.factorio.com/mods/kyranzor/robotarmy)

## Credits
* YuokiTani for the great models of the Droids
* Klonan for his Combat Units and permission to integrate the mod into mine, and his great work with the Unit Control mods
* Dauphin for his significant contributions to the codebase for squad AI and performance enhancements
* Earendel for inspiration and code examples for the RTS-style control of units from the AAI Programmable Vehicles mod.
* Felipe Bueno Aliski Alves for the Brazilian Portuguese translations
* Varoga for the russian translations
* cyril-orlov for the Factorio v2.0 migration work

## Donations
If you are feeling generous or thankful for the work i've done, feel free to donate to me so I can bribe my wife with chocolate to help her put up with my late nights! Click the image below:
[![](https://www.paypalobjects.com/en_US/i/btn/btn_donateCC_LG.gif)](https://www.paypal.me/KyranF)
Or simply use this: [Donate](https://www.paypal.me/KyranF)
