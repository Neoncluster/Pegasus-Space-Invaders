AAMBER PEGASUS SPACE INVADERS — STAGE 36 RECOVERY PACKAGE
=======================================================
Recovered 10 December 2026. Latest identifiable source files are named Stage 36.
Their internal comments still say Stage 34. Original files are preserved unchanged;
no game code has been modified. Final release approval could not be independently
established from the available history.

RAM VERSION — stock 4K machine
  RAM/stage36.asm   Complete Motorola 6809 assembly source
  RAM/stage36.lst   Original assembler listing
  RAM/stage36.bin   Original raw binary, 3200 bytes ($B000–$BC7F)
  Load at $B000 and execute G B000 using a compatible monitor.
  JMP at $B000 transfers control to $B08A. Stack starts at $BDFF.
  Earlier development history confirms a RAM Invaders build played on Monitor 2.3;
  this exact recovered binary has not been freshly emulator-tested here.
  Rebuild: cd RAM; lwasm -f raw -o stage36.bin --list=stage36.lst stage36.asm

ROM VERSION — Monitor 1.1 / MAME pegasus
  ROM/invaders36.asm   Complete 6809 assembly source
  ROM/invaders36.lst   Original assembler listing
  ROM/invaders36.bin   Original raw ROM payload, 3149 bytes ($1000–$1C4C)
  ROM/INVADERS36_4K.bin   4096-byte image, padded with 947 bytes of $FF
  MAME command (from the ROM directory, with BIOS installed):
    mame pegasus -bios 11r2674 -rom2 INVADERS36_4K.bin -window -nomaximize -resolution 800x600
  Select INVADERS via the monitor menu (I).
  Physical 2732: original source notes say to change ORG $1000 to the actual
  EPROM address ($D000 or $C000) and use the board's machine ID for non-demo
  hardware. Reassemble and pad; the supplied image is for the MAME $1000 mapping.
  Physical EPROM relocation and programming have not been tested.
  Rebuild: cd ROM; lwasm -f raw -o invaders36.bin --list=invaders36.lst invaders36.asm
  Then pad with $FF to 4096 bytes (or use build.py from the package root).

CONTROLS
  A / S — left / right; SPACE or M — fire.

VERIFICATION
  Both ASM files match the source text in their original listings (ignoring
  trailing whitespace). All emitted listing bytes match their recovered binary.
  The 24-byte ALIVE reservation ($B040–$B057) in RAM is zero filled.
  The padded ROM retains the exact original payload and adds $FF only.
  verify.py repeats these checks; SHA256SUMS.txt records all packaged files
  except the checksum list itself. build.py can rebuild with LWASM installed.
  No fresh assembly, MAME run, or physical hardware test was performed here.
  No cassette WAV is included; this archive preserves the original raw RAM binary.
