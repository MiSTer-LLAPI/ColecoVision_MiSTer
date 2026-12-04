# ColecoVision LLAPI controller profiles

## Status

This Enhanced 1.2 variant extends the published controller-profile source
`MiSTer-LLAPI/ColecoVision_MiSTer` at
`5a4bbe57649de22e2c7466b55b72bf3dbecdfc40`. It preserves all eight controller
profiles, USB composition, the native keypad encoder, keyboard bindings and
player swap. Controller identity selects the profile independently per port;
there is no manual profile selector.

The previous experimental RBF remains available beside the separately named
`ColecoVision_LLAPI12_Experimental_20261204.rbf`. The functional, compiler and
timing evidence belongs to each exact source commit and binary, not to the
filename alone. This source does not claim full physical CDC acceptance or
successful tests on real MiSTer/adapter/controllers. Synthetic reports test the
selected data contract and are not captures from hardware. A failed timing gate
must remain visible even if compilation produces an experimental RBF.

## Enhanced LLAPI 1.2 transport

`llapi/rtl/llapi_protocol.sv` is the exact Enhanced 1.2 transport already used by
the native Jaguar/Intellivision/Atari 5200 work. Its SHA-256 is
`e25b23648bab350b452ddf95bc0c02bc0d53407a7751d3ca95de125f6c5de88a`.
The project compiles it and `llapi/rtl/llapi_controller_port.sv`; the previous
`rtl/llapi.sv` is removed from this variant and from the compiled file set.

The shared adapter enables immediate repolling, retains the extended poll ACK
on physical port 1 only, and disables automatic mode writes and the command
interface. No rumble, firmware configuration or new controller command support
is claimed. It exports the complete status report and invalidates ownership on
link faults. The adapter preserves all 24 raw buttons and all 72 raw analog/HAT
bits. It normalizes derived direction buttons using the whole HAT byte: only
0–7 are directions, so malformed values such as 16 and 255 remain neutral.
The canonical transport itself is not patched for this integration.

The transport rejects identities `0x00`, `0xf1`, `0xfe` and `0xff`; these release
LLAPI ownership to USB. In particular, the old ambiguous ID-0 activity fallback
is no longer available on the physical LLAPI link. The eight explicit profiles
below retain their mappings. A partial replacement report keeps the previous
complete snapshot coherent until a full replacement arrives or the receive/link
watchdog expires. It cannot publish a new identity with old button or axis data.
Reset and OSD disable flush the transport and existing CDC mailboxes; reconnect
requires a fresh complete report.

## Controller mappings

IDs and keypad positions are based on the manufacturer's [DeviceBuddy IDs][ids]
and [global mapping table][table]. Raw button numbers below are zero-based.

| Controller | ID | Fire 1 | Fire 2 | Purple | Blue | Directions |
|---|---:|---|---|---|---|---|
| Coleco | 1 | raw 0 | raw 1 | USB | USB | HAT |
| Coleco SAC | 34 | raw 0 | raw 1 | raw 2 | raw 3 | HAT |
| Jaguar | 11 | C / raw 0 | A / raw 7 | Pause / raw 5 | Option / raw 4 | HAT |
| SNES NTT Data | 47 | B or L / raw 0 or 6 | A or R / raw 1 or 7 | Y / raw 2 | X / raw 3 | HAT |
| Atari 5200 | 6 | raw 0 | raw 1 | USB | USB | Main X/Y |
| Intellivision | 14 | Bottom left / raw 0 | Top / raw 1 | Bottom right / raw 2 | USB | Main X/Y |
| Atari keypad | 43 | USB | USB | USB | USB | USB |
| Atari 7800 | 4 | raw 0 | raw 1 | USB | USB | HAT |

The Jaguar, NTT, SAC and 5200 action mappings preserve the existing Coleco
wrapper's selected layout. Jaguar B has no assigned action in that established
layout. This is a Coleco destination map, not the Jaguar destination map.

The first seven controllers provide the twelve-key keypad:

| Source raw bits | Coleco keypad |
|---|---|
| 8–16 | 1–9 |
| 17 | `*` / Intellivision Clear / Atari keypad position 10 |
| 18 | 0 / Atari keypad position 11 |
| 19 | `#` / Intellivision Enter / Atari keypad position 12 |

Atari 7800 has no numeric keypad; the same player's USB device can supply it.
For standalone Atari keypad, USB supplies directions and all four actions.
For other explicit profiles, USB supplies only the controls marked USB above.
An LLAPI-owned control that is released is not reasserted by a held USB input.

Other controller identities retain the pre-existing generic mapping. Ordinary
SNES ID 27 and other gamepads therefore keep that legacy path; they are not
declared SNES NTT profiles. The generic layout remains raw 0/6 for Fire 1,
raw 1/7 for Fire 2, raw 2/3 for Purple/Blue, the existing keypad positions and
HAT. This preserves existing behaviour without establishing new compatibility
claims for every possible controller ID.

Other generic controller IDs remain available only when accepted by the 1.2
transport. The rejected IDs and USB fallback are described above. Decoder-only
unit tests retain the previous ID-0 mapping checks to detect accidental changes
to the shared mapping module; they do not enable ID 0 on the physical link.

### Axes and special controls

The first two unsigned analog bytes are X/Y. Atari 5200 and Intellivision use
strict comparisons below 50 or above 200; exactly 50 and 200 are neutral on that
axis. The Coleco destination has eight digital directions, so this conversion
does not preserve the Intellivision disc's sixteen positions or continuous 5200
motion. Actual axes, orientation and thresholds require hardware captures.
The existing 5200 mapping dispute in the manufacturer's sources is not resolved
by simulation.

SAC spinner/rotary functionality is not implemented. NTT extra keys beyond the
common keypad are ignored by its explicit profile. Atari 5200 Reset/Start/Pause
are not assigned to console reset or menu functions by this profile. The
historical OSD shortcut is retained where applicable and is gated by a coherent
valid report; keypad/7800 profiles do not generate it.

## Input path and fixes

Both physical ports are composed with their corresponding USB inputs before
the existing player-swap option. The previously misspelled HPS USB signal names
are corrected, and USB now reaches the game when LLAPI is unavailable. The
Coleco keypad's original priority encoder and electrical pin mapping are
unchanged, including Purple/Blue encoding and single-key priority behaviour.

The Enhanced 1.2 engine publishes identity, buttons and axes together after a
complete status report. `LLAPI_VALID` denotes that snapshot and `LLAPI_UPDATE`
marks publication or fault notification. The adapter's validity is explicitly
gated by the engine's link-fault indication. Coherent report retention,
receive-start qualification, receive timeout and recovery are exercised through
the actual open-drain wire pins, not by forcing internal registers.

The 50 MHz decoder produces native Coleco inputs, an ownership mask and the OSD
flag. A four-phase request/acknowledge mailbox transfers these together to the
core clock. No raw type or separately synchronized button bus selects the USB
mask in the core domain. A queued invalidation is delivered before a subsequent
reconnect, including when a destination clock is temporarily stopped.

The original platform clock constraints remain unchanged. The additional
`rtl/llapi_cdc.sdc` inventories both mailboxes and applies 88 physical net bounds:
84 data/valid nets and four handshake nets, each at 8 ns. Register preservation
and synchronization assignments are scoped to this mailbox entity. **These
constraints are not a measured physical CDC pass.** Fitted full paths, inserted
logic, clock uncertainty, synchronization stages and every operating corner
still need review before a stable release.

## Keyboard keypad

The upstream [keyboard-to-keypad bindings][keyboard] are backported without
pulling in unrelated upstream changes. Keyboard input follows logical players
after joystick swap. Reset and OSD clear held keyboard keys.

| Coleco keypad row | Logical P1 keyboard | Logical P2 keyboard |
|---|---|---|
| 1, 2, 3 | 1, 2, 3 | 8, 9, 0 |
| 4, 5, 6 | Q, W, E | I, O, P |
| 7, 8, 9 | A, S, D | K, L, ; |
| `*`, 0, `#` | Z, X, C | comma, period, slash |

## Reproduce functional validation

Requires Python 3, Tcl and Icarus Verilog 12 or later:

```sh
python3 llapi/tests/run_tests.py --output /tmp/coleco-llapi-validation
```

Use `--iverilog /absolute/path/to/iverilog` when it is not on PATH. The runner
records source hashes and separate logs in `VALIDATION.json` and reports:

- 714 profile checks covering eight explicit types, all 24 raw buttons and all
  byte values of the two axis-based profiles.
- All 24 keyboard key bindings, presses/releases, simultaneous players,
  extended-code rejection, reset and OSD.
- Mailbox widths 1, 41 and 112, asynchronous clock ratios, stopped destination
  clock, coalescing, a disconnect/reconnect barrier and reset.
- Nineteen complete reports through two actual serial engines and open-drain
  peers, mixed controllers, USB ownership, release, generic gamepads, ID-0
  rejection, invalid ID, partial abort/watchdog, timeout and OSD.
- Exact Tcl constraint coverage and rejection of missing, duplicate or
  ambiguous register selections. This is a Tcl mock, not Quartus verification.
- Real-wrapper USB/port/swap connections and unchanged native keypad encoder.
- Both production ACK configurations with 83/82 independent pin assertions:
  all 24 button/72 analog bits, HAT 0–7/16/255, consecutive-high receive-start
  qualification after noise, immediate repoll, error identities, coherent
  partial frames, receive watchdog, reconnect and disable/reenable.
- The exact 1.2 engine hash, adapter binding and compiled QIP file set.

The full wrapper contains VHDL/vendor modules and existing SystemVerilog array
constructs outside these simulation targets. These tests are not a substitute
for compiling the complete project with Quartus.

[ids]: https://github.com/ulao/DeviceBuddy/blob/ebebde02951e61784d5d69d52e54f45d07fdb6ca/bliss_box_api.js
[table]: https://docs.google.com/spreadsheets/d/1Bk3j5kaKfV1tOfzCq3GLKFsff027RdmwOuSfBLM3Ims/edit
[keyboard]: https://github.com/MiSTer-devel/ColecoVision_MiSTer/blob/af4d36f3440a2b77f75944ad931f8f58622d12a6/ColecoVision.sv

## Experimental compilation workflow

The `feature/llapi12-controller-profiles` branch has a workflow that runs the
functional regression first, then compiles the explicit `ColecoVision` revision
in a digest-pinned Quartus container. To reproduce the compile locally:

```sh
python3 llapi/build_candidate.py --revision ColecoVision --output /tmp/ColecoVision-llapi-build
```

Use a new empty output directory and a clean committed source tree. The helper
records `driver_version: "1.2"`, the canonical driver path/hash, the source
commit/tree, hashes of all tracked inputs, original compiler
reports, generated build ID, and any newly generated RBF. A fresh RBF is retained
even if compilation or timing later fails; stale or empty files are never accepted.
The workflow uploads this evidence on failure as well as success.

`compile_and_timing_passed` requires a successful compiler result, a fresh RBF
and finite, nonnegative setup, hold, recovery, removal and minimum-pulse-width
slack in every reported row. It does **not** establish full-path CDC acceptance:
`physical_cdc_passed`, `candidate_accepted` and `stable_accepted` remain false
until the separate physical and hardware work is complete. These original
project clock/corner settings do not automatically cover every runtime mode.
The workflow does not publish to Update All or replace a stable core.

The build-evidence regression can be run with:

```sh
python3 -m unittest discover -s llapi/tests -p test_build_gates.py -v
```
