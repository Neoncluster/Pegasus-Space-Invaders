SPACE INVADERS STAGE 39 — FULL FIRQ, BARRIER SCHEDULING CANDIDATE

Stage 38 is the unchanged baseline. Stage 39 preserves the 16-row monitor
scan, original art and collision rules, 36R renderer and 2,2,2,3-frame cadence.
No monitor or emulator changes. Do not regard this as a hardware-proven release.

RAM: RAM/stage39.bin, load and execute B000, 3389 bytes; last byte BD3C.
ROM: ROM/INVADERS39_4K.bin, CPU-order 4096-byte padded MAME rom2 image, 1000
origin; ROM/invaders39.bin is the 3333-byte unpadded program. For physical
EPROMs select the appropriate socket origin, machine ID and wiring transform
using build39.py. Stack begins BD9E, measured normal test minimum BD89;
76 bytes between end-exclusive RAM program and observed low-water stack.

Scheduling changes:
- Four state bytes track projectile stage, preceding barrier stage, free credit,
  and completed frame counter. The first barrier contact waits for a completed
  monitor frame. Only the immediately adjacent projectile stage may reuse that
  interval, and only if the counter still agrees and the credit is unused.
  Two transactions maximum per window; the third must wait for a fresh frame.
- Main delay checks the existing deadline without first waiting another frame
  only after a single fresh barrier transaction with its credit unspent and the
  same frame counter. After a paired transaction, it retains a fresh wait.
  The intervening projectile/explosion/UFO paths are limited by game structure;
  nested animation/countdown delays and wave rebuilds invalidate the credit.
  The next main-loop keyboard scan is explicitly included in stress checks.
- All other frame waits and the original masking/PAGE sequence remain. Initial
  PCG load is still masked. Wave initialization still uploads one character per
  frame. No change to graphics data (byte-for-byte verified) or hit semantics.

Results from the included Python instruction subset + actual monitor ROM model:
- 800 normal gameplay comparisons vs Stage 36R (100 per RAM/ROM x four monitors).
  All snapshots match; normal modeled speed 22.222 updates/s. No live MAME test.
- 48 original forced update scenarios repeated. Full formation only ~40 ms;
  one barrier contact ~41 ms vs 60; two ~60 vs 80; three ~61 vs 100.
- 144 independent barrier row/shape/direction tests; pixel contents and returns
  match; maximum individual modeled masked interval 1081 cycles.
- 224 additional differential stress scenarios against Stage 38, all seven
  projectile subsets, two cadence phases, movement on/off, heavy UFO and
  explosion tail, four monitors and both builds. All snapshots matched.
  Model checks protected intervals and the subsequent keyboard scan. Minimum
  observed margin before next nominal interrupt = 785 cycles, maximum elapsed
  after monitor RTI at protected-operation end = 2585 cycles. Worst expanded
  update 61640 cycles vs 99990 in Stage 38. No case was slower by >100 cycles.
- 16 transition comparisons (RAM/ROM, MON 1.0/2.3a) with ship hit, game-over
  restart, next wave and same-cell multiple impacts. All snapshots matched;
  checked credit invalidation and protected-operation deadlines.

These are scenario tests, NOT a certified worst-case execution-time proof.
The model uses approximate opcode timing, an ideal 20,000-cycle frame, deferred
FIRQ during masking, simplified SYNC and PIA/PAGE semantics. It cannot validate
physical 8/32 us pulse behavior, actual gating, electrical jitter or screen
tearing. The 785-cycle margin is a modeled observation, not a guaranteed hardware
margin. A timing-corrected emulator and eventual physical validation are still
required; normal MAME alone cannot establish native speed or display stability.
The scheduler adds 66 bytes in RAM, 62 in ROM. It deliberately leaves a fresh
wait following a shared pair, rather than over-optimizing away safety margin.

Reproduce: python3 make39.py (derive from original Stage 38 assembly);
python3 build39.py (verify binaries and regenerate listings); python3 verify39.py;
python3 stress39.py; python3 stress39_barrier.py; python3 stress39_extended.py;
python3 stress39_transitions.py. Original Stage 38 and 36R reference sources and
user-provided monitor ROMs included for reproducibility. Python stdlib only.
