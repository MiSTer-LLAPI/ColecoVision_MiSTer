#!/usr/bin/env python3
"""Reproduce Coleco controller tests; no Quartus/hardware claims are made."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

BASE = "3f78d7fa4ebdd8aafc83eb49d815721ca0615954"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", type=Path)
    parser.add_argument("--iverilog", default=os.environ.get("IVERILOG", "iverilog"))
    args = parser.parse_args()
    root = Path(__file__).resolve().parents[2]
    output = (args.output or Path(tempfile.mkdtemp(prefix="coleco-llapi-"))).resolve()
    output.mkdir(parents=True, exist_ok=True)
    compiler = shutil.which(args.iverilog)
    if not compiler:
        raise SystemExit("iverilog not found; supply --iverilog or IVERILOG")
    vvp = Path(compiler).with_name("vvp")
    results = []

    def run(name, command):
        result = subprocess.run(command, cwd=root, text=True, capture_output=True)
        (output / (name + ".log")).write_text(result.stdout + result.stderr)
        if result.returncode:
            raise SystemExit(f"{name} failed: {result.stdout}{result.stderr}")
        return result.stdout.strip()

    rtl = ["llapi/rtl/llapi_protocol.sv", "llapi/rtl/llapi_controller_port.sv", "rtl/llapi_snapshot_cdc.sv", "rtl/coleco_llapi_profile.sv",
           "rtl/coleco_llapi_bridge.sv", "rtl/coleco_keypad_keyboard.sv"]
    cases = [("profiles", "tb_profiles", []), ("keyboard", "tb_keyboard", [])]
    cases += [(f"mailbox_{width}_{half}", "tb_snapshot_cdc",
               [f"-Ptb_snapshot_cdc.WIDTH={width}", f"-Ptb_snapshot_cdc.DEST_HALF={half}"])
              for width, half in ((1, 7), (41, 7), (112, 31))]
    cases.append(("serial_bridge", "tb_serial_bridge", []))
    cases += [(f"llapi12_port_ack{ack}", "tb_llapi12_port", [f"-Ptb_llapi12_port.EXTENDED_ACK={ack}"]) for ack in (0, 1)]
    for name, top, parameters in cases:
        executable = output / (name + ".vvp")
        sources = rtl + [f"llapi/tests/{top}.sv"]
        if top in ("tb_serial_bridge", "tb_llapi12_port"):
            sources += ["llapi/tests/llapi_test_peer.sv"]
        run(name + "_compile", [compiler, "-g2012", "-s", top, *parameters,
                               "-o", str(executable), *sources])
        log = run(name, [str(vvp), str(executable)])
        if "PASS " not in log:
            raise SystemExit(f"{name} did not reach its non-vacuous PASS checkpoint")
        results.append({"case": name, "passed": True, "result": log.splitlines()[0]})
        print(log.splitlines()[0], flush=True)
    log = run("cdc_inventory", ["tclsh", "llapi/tests/test_cdc_constraints.tcl", "rtl/llapi_cdc.sdc"])
    results.append({"case": "cdc_inventory", "passed": True, "result": log})

    # Verify integration into the real wrapper and preserve the original native
    # keypad encoder; also verify the exact production Enhanced1.2 selection.
    top = (root / "ColecoVision.sv").read_text()
    old_top = subprocess.check_output(["git", "show", BASE + ":ColecoVision.sv"], cwd=root, text=True)
    marker = "localparam cv_key_0_c"
    native_encoder = lambda s: s[s.index(marker):s.index("endgenerate", s.index(marker)) + len("endgenerate")]
    assert native_encoder(top) == native_encoder(old_top), "Native keypad encoder changed"
    for required in (".joystick_0(joy_usb_0)", ".joystick_1(joy_usb_1)",
                     ".usb0(joy_usb_0), .usb1(joy_usb_1)", ".joystick0(joy0), .joystick1(joy1)",
                     "wire [31:0] joya = status[3] ? joy1 : joy0;",
                     "wire [31:0] joyb = status[3] ? joy0 : joy1;", ".ps2_key(ps2_key)"):
        assert required in top, "Missing real-wrapper input path: " + required
    assert "joy0_usb_0" not in top and "joy1_usb_1" not in top
    driver = (root / "llapi/rtl/llapi_protocol.sv").read_bytes()
    assert hashlib.sha256(driver).hexdigest() == "e25b23648bab350b452ddf95bc0c02bc0d53407a7751d3ca95de125f6c5de88a", "Enhanced1.2 transport changed"
    bridge = (root / "rtl/coleco_llapi_bridge.sv").read_text()
    assert "llapi_controller_port #(.EXTENDED_POLL_ACK(p == 0)) driver" in bridge
    qip = (root / "files.qip").read_text()
    assert "SYSTEMVERILOG_FILE rtl/llapi.sv" not in qip
    assert all(path in qip for path in rtl)
    assert "SDC_FILE rtl/llapi_cdc.sdc" in qip
    results.append({"case": "wrapper_and_unchanged_contracts", "passed": True,
                    "native_keypad_sha256": hashlib.sha256(native_encoder(top).encode()).hexdigest()})
    summary = {"accepted_for_functional_review": True, "base": BASE, "tests": results,
               "driver_version": "1.2", "driver_sha256": hashlib.sha256(driver).hexdigest(),
               "quartus_compiled": False, "physical_cdc_verified": False, "hardware_tested": False,
               "sources_sha256": {path: hashlib.sha256((root / path).read_bytes()).hexdigest()
                                  for path in [*rtl, "ColecoVision.sv", "files.qip", "rtl/llapi_cdc.sdc"]}}
    (output / "VALIDATION.json").write_text(json.dumps(summary, indent=2) + "\n")
    print(f"PASS {len(results)} checks/suites; reports: {output}")


if __name__ == "__main__":
    main()
