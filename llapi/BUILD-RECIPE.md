# ColecoVision upstream refresh — prepared Quartus 17 recipe

This recipe is prepared in a separate local branch based on published source
commit `4f95d7d00577f43ae6ff36de42c57f735cff897b`. It has not been published,
dispatched or used to compile Coleco. The reviewed source branch/draft PR
remains unchanged until the recipe is reviewed.

## Compiler and source contract

The compiler image is fixed to:

```
raetro/quartus@sha256:55442b161163dc7723e3d4917ce046fcb682478365fe9320756c9a4ae7d7d4ce
```

The original version output must identify **17.0.2 Build 602 Lite Edition**.
The same image/version was observed in the SMS pilot. That observation is
compiler provenance, not a Coleco compilation or compatibility result.

The upstream QPF declares 17.0 and the upstream QSF records 17.0.2 Standard
Edition. This recipe commits one explicit QSF edit to record 17.0.2 Lite
Edition before the build. Both preflight and the native functional guard
require the rest of the QSF, including its original newlines, to equal the
pinned upstream bytes. No runtime mutation exception is permitted.

Preflight requires a clean committed checkout, the exact workflow trigger
SHA when invoked by Actions, both upstream `af4d36f3` and previous LLAPI1.2
`01d9247c` as ancestors, and the canonical protocol/adapter hashes. It checks
that the native platform SDC is unchanged and that generated project
directories are empty. The functional source guard checks all emulation,
memory, native save-state, clock and input contracts preserved by this port.

## Functional and latest-source gates

The workflow runs the build-helper rejection tests and the full Coleco
functional suite before entering the compiler wrapper. The wrapper separately
requires all 13 successful functional cases and an exact current-source hash
inventory. It archives the unchanged receipt in the build evidence. Missing,
incomplete, failed, duplicated or differently sourced evidence stops before
Docker. The wrapper therefore has the same functional requirement when used
outside Actions.

`latest_upstream.py` queries the literal public
`MiSTer-devel/ColecoVision_MiSTer` master ref. It compares the live result and
the selected provenance fields with the reviewed `UPSTREAM.json`. Network
failure, a changed commit, an ambiguous ref or changed provenance is fatal.
The wrapper repeats this query before downloading the image and immediately
after the download, before the version probe/compile.

## Coleco constraints and evidence

The two mailboxes each transfer 48 data bits plus validity. The existing
scoped preservation assignments remain unchanged in `files.qip`, including
router optimization protection and both first synchronizer stages. The
102 additional 8 ns net bounds in `rtl/llapi_cdc.sdc` remain unchanged. The
only SDC edit improves the exact-register-query error with count and names.
The Tcl fixture now models TimeQuest's expansion of router-created
`~DUPLICATE` registers and rejects ambiguous queries; it also verifies all
eight preservation assignments and rejects a broadened scope. This is a
fixture, not a fitted-netlist audit.

The host Python wrapper runs the revision `ColecoVision` with the actual
Quartus commands inside a separately named container. Every container is
cleaned up after success, failure or timeout; cleanup failure is fatal.
Native compilation reports are archived before the separate
`quartus_sta --multicorner=on --do_report_timing` command, since native
`TIMEQUEST_MULTICORNER_ANALYSIS` remains OFF.

Report gates require setup, hold, recovery, removal and minimum pulse width;
slow/fast 1100 mV corners at -40 C and 100 C; finite nonnegative slack/TNS;
both actual native and LLAPI SDC files successfully read; and two implemented
LLAPI engines with every Coleco integration source used in the synthesized
netlist. The exact timing warning 332148 is retained and fails timing; it
is not mislabeled as an SDC-read failure. Every other error/critical warning
and ignored or ambiguous LLAPI constraint still fails constraints.

Original QSF/QPF/QIP/SDC/Tcl files, post-build settings, logs, map/fit/STA
reports and hashes are retained. A newly generated RBF is archived even if
timing or another gate rejects it. The workflow still fails, and the
manifest keeps hardware, stable and full-path physical CDC acceptance false.
No binary is installed or published by this workflow.

## Provenance and commands after review

The runner and report readers are derived from SMS source
[`b61fec67`](https://github.com/MiSTer-LLAPI/SMS_MiSTer/commit/b61fec67b3fb359f96d1980230220e3f63658da4),
tree `56aab2fbc6fc801b36803d9d7f2cbd9ddc148331`.
[REUSE.json](build_helpers/REUSE.json) records the original helper hashes.
Report-reader function bodies are unchanged; required paths, source
provenance, revision, mailbox width/count and container label are adapted
explicitly for Coleco. The current-source functional receipt gate is new.

After review, the intended sequence in a fresh checkout is:

```sh
python3 -B -m unittest discover -s llapi/build_helpers -p 'test_*.py' -v
python3 -B llapi/tests/run_tests.py --output llapi-reports/functional
python3 -B llapi/build_candidate.py --revision ColecoVision \
  --functional-receipt llapi-reports/functional/VALIDATION.json \
  --output llapi-reports/build
```

The workflow's push trigger is restricted to the reviewed candidate branch
`feature/llapi12-upstream-refresh`, so it can run before the workflow reaches
the default branch. The isolated recipe branch has no push trigger. Manual
dispatch becomes available in the UI when the workflow is on the default
branch. Publishing or running this recipe has not occurred in this phase.

Any later experimental distribution must use the distinct name
`ColecoVision_Upstream_LLAPI12_Experimental_20261204.rbf` in
`_SNAC+LLAPI Enhanced/_Experimental`, after reviewing the real evidence.
The existing Coleco experimental RBF must not be overwritten.
