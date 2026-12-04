#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
"""Fail closed until the upstream-refresh build recipe has been reviewed.

The parent commit01d9247c retains the old controller-profile build helper.
It targets the earlier Quartus20/41-bit-mailbox integration and cannot certify
this upstream17/raw48 candidate. Functional validation is available separately
through llapi/tests/run_tests.py. No compiler or artifact action is performed.
"""
import sys


def main():
    print(
        "BUILD BLOCKED: Coleco upstream-refresh source candidate has no reviewed "
        "Quartus build recipe. The inherited Quartus20/88-bound recipe is not "
        "valid for the native17/raw48/102-bound integration. Run functional "
        "tests separately; prepare the pinned compiler, latest-upstream, "
        "ancestry, multicorner timing and source-evidence gates before building.",
        file=sys.stderr,
    )
    return 2


if __name__ == "__main__":
    raise SystemExit(main())
