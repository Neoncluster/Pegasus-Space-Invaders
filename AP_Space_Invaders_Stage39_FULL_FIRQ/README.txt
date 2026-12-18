SPACE INVADERS STAGE 38 — FULL MONITOR FIRQ INTEGRATION CANDIDATE
==============================================================
This is a new test candidate, not a verified physical-hardware release. Stage 36R
is preserved in reference36R. No monitor ROM modifications. No reduced-screen
or bypassed-scan MAME variant. Both game binaries enable the original FIRQ
routine after initial graphics loading, leave all 16 displayed rows enabled,
and use TOCKS ($BDC2) for scheduling. Ordinary IRQ remains masked. Use an
initialized monitor appropriate to the hardware revision.

RAM: RAM/stage38.bin, load/execute $B000, 3323 bytes. Stack starts $BD9E;
program ends at $BCFA inclusive. ROM: ROM/INVADERS38_4K.bin, CPU-order padded
image assembled at $1000 (MAME rom2); unpadded ROM/invaders38.bin = 3271 bytes.
The MAME ROM is NOT a board-specific physical EPROM image. For physical ROM
select the socket origin and machine ID and apply the board's ROM wiring
transform; see build.py. RAM is the preferred first test. No physical test or
live MAME test was performed by the assistant.

Changes: full 36R renderer and graphics preserved; monitor keyboard and cursor
inhibited, clock overlay off; monitor PIA DDR/control registers not reset;
port-B low nibble is explicitly selected as 7 (blank, PCG, PAGE high, keyboard
bank 0), 15 (bank 1), or 3 (PAGE low for PCG access). Keyboard transactions
mask FIRQ briefly. Barrier hits wait for a fresh completed monitor frame before
masking FIRQ, access PCG with PAGE low, and restore PAGE/CC before return.
Barrier rebuild uploads one character per fresh frame, adding roughly 480 ms
at wave setup. Initial PCG loading is masked, then FIRQ enabled before first
wave setup. Exit resets monitor with interrupts masked. Timer cadence is
2,2,2,3 frames per update, nominally 22.22 updates/sec at 50Hz. Delays account
for time spent doing useful work; if work runs late, wait for a fresh frame.
No change to alien step, player/UFO movement, graphics, collision rules, etc.

MODEL VERIFICATION (not an actual physical speed measurement)
- Both 36R reference binaries reproduced from source; both 38 builds assembled.
- PCG artwork tables exactly match 36R.
- 4 original monitor ROMs: 1.0, 1.1, 2.2, 2.3a. Each RAM/ROM run compares
  startup and 100 scripted game updates against 36R: 800 update comparisons.
  Screen bytes, PCG memory, selected game variables, scores and alien states
  matched in these tests. No long-session coverage is claimed.
- RAM runs executed all instructions of each original monitor FIRQ routine.
  ROM runs accelerate only the verified identical scan template instruction
  block, retaining its register effects and 32-cycle cost. The full scan still
  consumes model time. Use --full-instructions to disable that acceleration.
- Lowest modeled stack pointer BD89; RAM remaining program-to-stack margin
  at that observed low-water mark = 142 bytes. Max observed runtime mask
  interval 1024 modeled cycles, not an exhaustive bound. The initial masked
  graphics loading is excluded. No masked runtime transaction crossed the
  modeled next-frame boundary. All delivered FIRQ register restores checked.
- Timing model assumes an initialized PIA, a 20,000-cycle frame, next 64-cycle
  SYNC edge, and deferred interrupt while masked. It does NOT model the
  electrical FIRQ pulse width, physical PAGE circuitry or video jitter.
  The test software's cycle and CPU models are limited subsets.
- 22.222 ticks/sec in the model (225 frames per 100 updates). This is a target
  achieved under the model's assumptions, not physical or MAME measured speed.

IMPORTANT: current unmodified MAME Pegasus driver generates periodic 400Hz
HOLD_LINE FIRQs and renders video independently at 50Hz. It does not model
PAGE or blanking. The full native scan is NOT bypassed in this game. MAME
may produce different timing, corruption, or stall; its gameplay speed is
not evidence of native speed. Source reference:
https://github.com/mamedev/mame/blob/master/src/mame/ausnz/pegasus.cpp

Rebuild: python3 build.py. Reproduce model tests: python3 verify_native.py
(optional --ram-only / --rom-only / --full-instructions). Original monitor
ROM inputs supplied by the user are included solely for reproducibility.
