# Space Invaders II

**Aamber Pegasus · 4 KB RAM · Motorola 6809 · v50**

Defend the ground against waves of 24 invaders. Dodge bombs, take cover behind four destructible shields and watch for the flying saucer crossing the top of the screen. You start with three lives and earn an extra life at 1,000 points.

| Opening formation | Nine invaders left |
| :---: | :---: |
| ![All 24 invaders above four intact shields](Screenshots/gameplay_01.png) | ![A flying saucer above nine invaders and damaged shields](Screenshots/gameplay_02.png) |

## Controls

| Key | Action |
| --- | --- |
| **Space** | Start the game |
| **A** / **S** | Move left / right |
| **M** or **Space** | Fire |
| **Y** / **N** | Play again / return to the monitor |

## Loading the game

The game runs on an unexpanded 4 KB Pegasus. Choose one of these versions.

**Cassette** · [Download the WAV](RAM/AP_InvaderII_v50_b000h.wav)

1. Press **M** at the software menu to enter the monitor.
2. Type `L`, press **Return** and play the WAV from the beginning. It lasts about 40 seconds.
3. When the monitor displays `INVADERS LOADED` and `B000-BD4C`, type `GB000` and press **'.'** (or **Return** in MON 3.0a).

**RAM** · [Binary](RAM/AP_InvaderII_v50_b000h.bin) · [Assembly source](RAM/AP_InvaderII_v50_b000h.asm)

Load the 3,405-byte binary at `$B000`. Type `GB000` at the monitor prompt and press **'.'** (or **Return** in MON 3.0a).

**ROM** · [4 KB image](ROM/AP_InvaderII_v50_1000h.bin) · [Assembly source](ROM/AP_InvaderII_v50_1000h.asm)

In MAME, select the `pegasus` machine and mount the image in `-rom2` at `$1000`. Press **I** to select **INVADERS II** from the software menu.

The ROM image uses CPU byte order and machine ID `$00`. Before programming a physical EPROM, check the socket address, machine ID and wiring for your Pegasus.

Screenshots were captured in the Pegasus FIRQ build of MAME. Cassette loading was verified in that emulator with MON 3.0a. Physical hardware testing is pending.
