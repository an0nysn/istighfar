# Astaghfirullah Path (Godot 4.5+)

Tap anywhere -> the character jumps to the next stone over the lava.
Every landing = one "Astaghfirullah" (Arabic + English). Every tap always succeeds.
At 100 you arrive in a green garden: Jannah. Progress is saved automatically.

## Run it on your PC (Fedora)
1. Download Godot 4.5 or newer (the "Standard" Linux x86_64 build) from https://godotengine.org/download/linux/
2. Unzip it, then run the Godot file inside (right-click > "Run", or in a terminal: `chmod +x Godot_v4*` then `./Godot_v4*`).
3. In the Project Manager click Import, choose this folder's `project.godot`, then press F5 (Play).
   On PC: click = tap, or press Space.

## Your own nasheed / humming
Put a file named `nasheed.ogg` (or `nasheed.mp3`) into the `audio/` folder.
It replaces the built-in calm hum automatically. Use a recording you own or have permission to use.

## Settings you can change (top of scripts/main.gd)
TARGET (100), SPACING (distance between rocks), JUMP_TIME, JUMP_HEIGHT, and the texts.

## Test the whole run quickly
godot --headless --path . -- --autotest
