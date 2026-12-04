# Coleco build evidence helpers

See [BUILD-RECIPE.md](../BUILD-RECIPE.md) for the exact compiler/source contract,
explicit QSF edition change and pending physical acceptance.

- `latest_upstream.py` rejects a changed or unavailable official master and
  any mismatch with the pinned Coleco provenance.
- `functional.py` binds all 13 successful functional cases to the current
  integration, test and native-source hashes before Docker can be invoked.
- `quartus_runner.py` fixes the image and exact 17.0.2 Build 602 Lite version,
  preserves command arguments and cleans up each named compiler container.
- `evidence.py` retains and rejects missing/failed original synthesis, SDC and
  five-category native/multicorner timing evidence. A negative timing result
  cannot become a successful build; any fresh RBF is retained for review.

Tests use clearly synthetic report/process fixtures. They do not execute
Quartus or establish fitted timing, CDC, hardware or controller compatibility.
Original SMS helper hashes are in [REUSE.json](REUSE.json); the Coleco paths,
provenance and 48-bit/102-bound contract are distinct.
