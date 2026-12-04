# ColecoVision LLAPI 1.2 — upstream-refresh candidate

## Source and current status

This candidate combines the existing Enhanced 1.2 source
[`01d9247c`](https://github.com/MiSTer-LLAPI/ColecoVision_MiSTer/tree/01d9247c974dafd3d560962f8fb463d86b16430d)
with the official MiSTer-devel master observed on 4 December 2026:
[`af4d36f3`](https://github.com/MiSTer-devel/ColecoVision_MiSTer/tree/af4d36f3440a2b77f75944ad931f8f58622d12a6).
The four upstream commits include the framework update, release, eight-slot
save states and two-player keyboard keypad support. [UPSTREAM.json](UPSTREAM.json)
records the exact commits, driver hashes, clocks, input layout and limitations.

This phase prepares and tests sources. It does **not** claim a new Quartus
build, RBF, timing acceptance, physical CDC acceptance or hardware result.
A future binary has the distinct planned name
`ColecoVision_Upstream_LLAPI12_Experimental_20261204.rbf`, under
`_SNAC+LLAPI Enhanced/_Experimental`. It must not replace the earlier
`ColecoVision_LLAPI12_Experimental_20261204.rbf` with different bytes.

## Manual inputs and the legacy behavior change

The earlier integration used the controller identity as the decoder selector
and explicitly documented that there was no manual profile choice. That was
an automatic physical-controller map, rather than a change of the emulated
Coleco/SG-1000 machine, but it did not provide the requested manual choice.

**Controller Inputs now selects P1 and P2 independently.** Both default to
USB. Choices 1–8 select the same eight existing controller maps; choice 9
selects the historical Generic raw map. Detection never writes or chooses
these settings. A named profile requires its corresponding reported identity;
a mismatched, absent or invalid report falls back to the same USB player.
There is no player renumbering. A valid neutral report still owns the controls
that the selected map supplies, so held USB game input cannot override it.

| Choice | Profile | Required ID | Fire 1 | Fire 2 | Purple | Blue | Directions |
| ---: | --- | ---: | --- | --- | --- | --- | --- |
| 0 | USB | — | Native USB | Native USB | Native USB | Native USB | Native USB |
| 1 | Coleco | 1 | raw 0 | raw 1 | USB | USB | HAT |
| 2 | Coleco SAC | 34 | raw 0 | raw 1 | raw 2 | raw 3 | HAT |
| 3 | Jaguar | 11 | C / raw 0 | A / raw 7 | Pause / raw 5 | Option / raw 4 | HAT |
| 4 | SNES NTT | 47 | B or L / raw 0 or 6 | A or R / raw 1 or 7 | Y / raw 2 | X / raw 3 | HAT |
| 5 | Atari 5200 | 6 | raw 0 | raw 1 | USB | USB | Main X/Y thresholds |
| 6 | Intellivision | 14 | Bottom left / raw 0 | Top / raw 1 | Bottom right / raw 2 | USB | Main X/Y thresholds |
| 7 | Atari keypad | 43 | USB | USB | USB | USB | USB |
| 8 | Atari 7800 | 4 | raw 0 | raw 1 | USB | USB | HAT |
| 9 | Generic raw | Any standard valid report | raw 0 or 6 | raw 1 or 7 | raw 2 | raw 3 | HAT |

Raw button indices are zero-based. The first seven named controllers keep
the common keypad map; Atari 7800 borrows its keypad from the same USB player.
Generic raw uses those same raw keypad positions without claiming that every
controller physically has those keys. Ordinary SNES ID27 is not SNES NTT.
Other physical models receive no new model-specific compatibility claim.

| Raw bits | Coleco keypad |
| --- | --- |
| 8–16 | 1–9 |
| 17 | `*` / Intellivision Clear / Atari keypad position 10 |
| 18 | 0 / Atari keypad position 11 |
| 19 | `#` / Intellivision Enter / Atari keypad position 12 |

The Jaguar map intentionally preserves the prior Coleco destination layout;
Jaguar B is not assigned. The two analog-based maps keep the existing strict
thresholds `<50` and `>200` on unsigned main X/Y, with 50 and 200 neutral.
They produce eight digital directions, not a sixteen-position Intellivision
disc or continuous Atari 5200 motion. Axis orientation, range and the known
5200 mapping disagreement still require hardware evidence.

SAC spinner/rotary input is not implemented. NTT keys outside the common
keypad and Atari 5200 Reset/Start/Pause retain their prior unassigned behavior.
The existing applicable LLAPI OSD chord remains; Atari keypad and 7800 maps
do not generate it. No rumble, mode-writing or new adapter command is added.

## Controller Guide

The Guide displays the last identified controller independently for each
physical port: the eight names and IDs above, **Other LLAPI**, **No LLAPI
report**, or **USB selected**. It explicitly labels this as sampled before
opening the OSD, when the protocol is paused. It must not be interpreted as
live connection information while that menu is open.

The name is derived from the same coherent type byte as the report in the
core clock domain. A correctly received Jaguar report can therefore appear
as Jaguar while the user still has Coleco selected; the input falls back to
USB until the user chooses the intended map. A disconnect or invalid report
clears the observation outside the OSD. Selecting USB releases that physical
port and shows USB selected; it does not change the other player's setting.

Four display bits per port fit the upstream `hps_io` 16-bit menu mask. Each
static row combines four H/h conditions. The [official Main parser][main]
consumes repeated conditions before the page marker and ORs the hide flags;
the test evaluates all 121 pairs of display states against the production
CONF_STR. No `hps_io`, framework or Main modification is needed.

## Native save states, USB and keyboard

The native eight-slot `.sst` implementation, memory/machine connections,
slot selector, F1–F8/Shift controls, OSD Save/Load entries, storage interface
and information messages remain the exact pinned upstream source.
`hps_io.info_req/info` belongs exclusively to the native save-state frontend;
the disabled legacy LLAPI popup is not reintroduced.

All USB bits above the 20-bit Coleco word survive the LLAPI ownership mask.
The new upstream Savestates modifier is bit20. **While a USB player holds
that modifier, its complete USB word takes priority**, including its own
D-pad for slot/save/load controls. This prevents a valid LLAPI map from
masking the native USB save-state directions. The original top then removes
that player's game input while the modifier is held, as upstream does.
The other player remains independent. Releasing the modifier restores the
selected LLAPI game input if its report is still valid. No LLAPI button is
silently assigned to Savestates.

The original keyboard-to-keypad bindings remain, including their placement
with logical players after joystick swap. They use the byte-identical helper
already present in the LLAPI parent, which releases keys on reset/OSD and
distinguishes extended scancodes. The native keypad OR, priority encoder,
electrical pin map and SG-1000 input expressions are unchanged.

The upstream status fields occupy bits0–16. P1 Input uses bits17–20 and P2
Input bits21–24. The unchanged status rewrite updates only the save-state
slot and preserves both input fields. A layout guard rejects upstream growth
into these fields; the functional test checks all 256 selector combinations
against all eight save-state slots.

## Transport, clock domains and physical port

The protocol engine, report adapter and four-phase mailbox remain byte-identical
canonical sources. The engine SHA-256 is
`e25b23648bab350b452ddf95bc0c02bc0d53407a7751d3ca95de125f6c5de88a`;
the adapter and mailbox hashes are recorded in UPSTREAM.json. Immediate repoll
and the physical P1 extended ACK remain, with automatic mode writes disabled.
The adapter rejects IDs00/f1/fe/ff and accepts HAT directions only for bytes0–7.

Each atomic mailbox now carries 48 consumed raw bits: identity8, buttons20,
main X/Y16 and strict HAT directions4. **Manual selection, decoding and USB
composition share the core clock.** No separately synchronized identity or
configuration bus selects a button map across domains. Raw buttons20–23 and
unused analog fields remain available at the unchanged transport adapter but
are not used by any of these existing Coleco maps.

The transport stays at50MHz, independent of the native PLL's declared
42.666MHz output. Vblank is synchronized separately into both transport
instances. Reset, OSD and a disabled input assert both mailbox resets together
and release them synchronously in their own domains. A new complete report
is required after invalidation. Partial reports cannot publish a new identity
with old controls; receive/link faults release ownership to USB.

One top-level mux owns USER_OUT. It releases every pin when both inputs are
USB or invalid saved selections. P1 uses0/1, P2 uses4/5, pin2 carries OSD while
LLAPI is selected, and3/6 remain released. Disabling one port does not disable
the other. The 102 additional 8ns net bounds cover both raw48 mailboxes,
validity, requests and acknowledgements; they add no false paths and do not
modify upstream timing constraints. Net bounds do not establish full-path,
all-corner physical CDC acceptance.

## Reproducible functional validation

With Icarus Verilog and Tcl available, use an empty output directory:

```sh
python3 llapi/tests/run_tests.py --output /path/to/new-empty-report-directory
```

Pass `--iverilog /absolute/path/to/iverilog` if needed. The runner preserves
compile/simulation logs and a VALIDATION.json with exact input hashes. It
records failure instead of promoting an incomplete run to functional approval.
Coverage includes all eight named maps, every raw button and analog threshold,
all256 identities under all16 saved selector encodings, the actual serial
transport, two independent clock ratios, raw48 atomicity, invalid HAT/IDs,
partial reports, timeout/reconnect, manual mismatches, Guide names/OSD retention,
USB complements, bit20 save-state controls and reset/OSD release.

`extract_native_routes.py` checks the native HPS/storage/info/menu, clock and
project contracts. It requires the complete RESET-to-end machine/save-state/
keypad portion of the production top to match upstream. It then extracts the
actual bridge, keyboard helper, native joystick/swap/keypad/status expressions
and real `savestate_keys` instance into the simulation fixture. These tests
exercise frontend controls, not a full FPGA emulation or proof that saved RAM,
CPU/audio/video state restores correctly on real hardware.

## Build and hardware work still pending

The published source candidate at4f95d7 keeps the old compiler recipe blocked.
This separate recipe branch prepares the [native17 build contract](BUILD-RECIPE.md)
for review without publishing it or launching Quartus. The upstream declares
**17.0.2 Standard Edition**. The recipe explicitly changes only that QSF edition
declaration to **17.0.2 Lite Edition**, matching the pinned image already probed
in the SMS build. Every other upstream QSF byte and all native SDC files remain
unchanged. Any tracked-byte mutation during the eventual build remains fatal.

The wrapper requires a complete functional receipt whose hashes match the
current source, queries official master before and after the image download,
verifies the exact compiler version and runs explicit multicorner STA. It
preserves original reports and any freshly generated RBF even when a gate
rejects the build. No Quartus, timing, physical CDC or hardware result for
Coleco follows from the helper tests or the previous SMS build.

[HARDWARE-TEST.pt.md](HARDWARE-TEST.pt.md) describes the pending physical checks.
Controller/cable/adapter/firmware availability for this Coleco candidate still
needs recording. Synthetic reports are not controller captures, and a working
RBF alone will not imply accepted timing, CDC or hardware behavior.

[ids]: https://github.com/ulao/DeviceBuddy/blob/ebebde02951e61784d5d69d52e54f45d07fdb6ca/bliss_box_api.js
[table]: https://docs.google.com/spreadsheets/d/1Bk3j5kaKfV1tOfzCq3GLKFsff027RdmwOuSfBLM3Ims/edit
[main]: https://github.com/MiSTer-devel/Main_MiSTer/blob/5aed6c86986fb84eb2087ac7958750b94d952c8c/menu.cpp#L2251-L2259
