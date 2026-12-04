#!/usr/bin/env python3
"""Extract the production input path and assert the unchanged upstream routes."""
import hashlib
from pathlib import Path
import re
import subprocess

UPSTREAM = "af4d36f3440a2b77f75944ad931f8f58622d12a6"
LLAPI_PARENT = "01d9247c974dafd3d560962f8fb463d86b16430d"
CANONICAL = {
    "llapi/rtl/llapi_protocol.sv": "e25b23648bab350b452ddf95bc0c02bc0d53407a7751d3ca95de125f6c5de88a",
    "llapi/rtl/llapi_controller_port.sv": "c049811ae75104598d4872e109aef84447cbd41024aec600795968194fb48e75",
    "rtl/llapi_snapshot_cdc.sv": "8ea0b26b738940fc15382c4b032257bb2400003644f874b7f04abd80d9361c27",
    "rtl/coleco_keypad_keyboard.sv": "ca2f34a2af287af14feb03a1e70c96352a4741f7f9307304b9214424871bbcd4",
    "llapi/tests/llapi_test_peer.sv": "dd01fb3c54b78aad27de09fd83f7cfb5fc7376b4eb82b10fd5522eb0b5ce6b77",
    "llapi/tests/tb_llapi12_port.sv": "38e551c7ba626255b8b1b6797834e6a1ba77f9195f83fc6b1127515854692eb3",
    "llapi/tests/tb_snapshot_cdc.sv": "f547391f5883f95b42caaf0000e8dbe13985e61d07c87cc2c96feba890656400",
    "llapi/tests/tb_keyboard.sv": "462a663b48664108676af29460c3bd2d49ec0ba8c38403f633cbd272c73c160a",
}


def between(source, first, last):
    assert source.count(first) == 1, first
    begin = source.index(first)
    assert source.count(last, begin) == 1, last
    return source[begin:source.index(last, begin)]


def instance(source, module, name):
    match = re.search(r"\b" + module + r"\s+" + name + r"\s*\(", source)
    assert match, (module, name)
    pos = match.end()
    depth = 1
    while depth:
        depth += (source[pos] == "(") - (source[pos] == ")")
        pos += 1
    assert source[pos] == ";"
    return source[match.start():pos + 1] + "\n"


def git_source(root, path):
    return subprocess.check_output(["git", "show", f"{UPSTREAM}:{path}"], cwd=root)


def extract(root: Path, destination: Path):
    source = (root / "ColecoVision.sv").read_text()
    upstream = git_source(root, "ColecoVision.sv").decode().replace("\r\n", "\n")
    assert not re.search(r"^(<<<<<<<|=======|>>>>>>>)", source, re.M), "Unresolved merge"
    assert '`include "sys/emu_ports.vh"' in source
    # Every memory, machine, audio/video, savestate and keypad encoder statement
    # after RESET is the exact current upstream text, including the USB bit20
    # modifier, joystick swap, keyboard OR and all savestate instance bindings.
    reset = "/////////////////  RESET  /////////////////////////"
    assert source[source.index(reset):] == upstream[upstream.index(reset):], "Native machine/input tail changed"
    clocks = "/////////////////  CLOCKS  ////////////////////////"
    hps = "/////////////////  HPS  ///////////////////////////"
    assert between(source, clocks, hps) == between(upstream, clocks, hps), "Native clocks changed"
    conf = between(source, "parameter CONF_STR", clocks)
    manual = between(conf, '\t"P1,Controller Inputs;",', '\t"O12,Aspect ratio,')
    assert conf.replace(manual, "") == between(upstream, "parameter CONF_STR", clocks), "Native menu/savestate info changed"
    assert 'P1O[20:17],P1 Input,USB,Coleco,Coleco SAC,Jaguar,SNES NTT,Atari 5200,Intellivision,Atari keypad,Atari 7800,Generic raw;' in manual
    assert 'P1O[24:21],P2 Input,USB,Coleco,Coleco SAC,Jaguar,SNES NTT,Atari 5200,Intellivision,Atari keypad,Atari 7800,Generic raw;' in manual
    assert "Sampled before OSD opened:" in manual
    # Native status uses bits 0..16. Reserve the next two four-bit fields and
    # reject an upstream layout growth before it can silently overlap them.
    native_indices = re.findall(r"\bstatus\[(\d+)(?::(\d+))?\]", upstream)
    native_used = {n for a, b in native_indices if a != "127"
                   for n in range(int(b or a), int(a) + 1)}
    assert native_used == set(range(17)), native_used
    assert "status[20:17]" not in upstream and "status[24:21]" not in upstream
    old_hps = between(upstream, "hps_io #", "// P1 keyboard-to-keypad decode")
    new_hps = between(source, "hps_io #", "//////////////////  LLAPI INPUTS")
    expected_hps = new_hps.replace("joy_usb_0", "joy0").replace("joy_usb_1", "joy1")
    expected_hps = expected_hps.replace("\t.status_menumask({8'd0, llapi_guide_state}),\n", "")
    assert expected_hps == old_hps, "Native HPS/storage/status/savestate route changed"
    assert new_hps.count(".ps2_key(") == new_hps.count(".info_req(") == new_hps.count(".info(") == 1
    assert "llapi_info_req" not in source and "llapi_info" not in source
    assert len(re.findall(r"\bassign\s+USER_OUT\s*=", source)) == 1
    assert "assign USER_OUT = llapi_selected ? llapi_user_out : 7'h7f;" in source

    for path, digest in CANONICAL.items():
        assert hashlib.sha256((root / path).read_bytes()).hexdigest() == digest, path
    native_files = ["ColecoVision.qsf", "ColecoVision.qpf", "Coleco_savestates.sst",
                    "sys/emu_ports.vh", "sys/hps_io.sv", "sys/sys.qip", "sys/sys.tcl", "sys/sys_top.sdc",
                    "rtl/pll.v", "rtl/pll/pll_0002.v", "rtl/savestate.sv", "rtl/savestate_keys.sv",
                    "rtl/cv_console.vhd", "rtl/cv_ctrl.vhd"]
    for path in native_files:
        expected = git_source(root, path)
        if path == "ColecoVision.qsf":
            original = b'LAST_QUARTUS_VERSION "17.0.2 Standard Edition"'
            selected = b'LAST_QUARTUS_VERSION "17.0.2 Lite Edition"'
            assert expected.count(original) == 1
            expected = expected.replace(original, selected, 1)
        assert (root / path).read_bytes() == expected, "Native file changed outside the reviewed QSF edition edit: " + path
    assert 'LAST_QUARTUS_VERSION "17.0.2 Lite Edition"' in (root / "ColecoVision.qsf").read_text()
    assert '.output_clock_frequency0("42.666000 MHz")' in (root / "rtl/pll/pll_0002.v").read_text()
    bridge = (root / "rtl/coleco_llapi_bridge.sv").read_text()
    assert ".CLK_50M(clk_50)" in bridge and ".LLAPI_SYNC(vblank_sync)" in bridge
    assert ".WIDTH(48)" in bridge and ".dst_clk(clk_core)" in bridge
    assert ".profile(selection), .controller_type(core_sample[47:40])" in bridge
    qip = (root / "files.qip").read_text()
    assert "SYSTEMVERILOG_FILE rtl/llapi.sv" not in qip
    for path in ("llapi/rtl/llapi_protocol.sv", "llapi/rtl/llapi_controller_port.sv", "rtl/llapi_snapshot_cdc.sv",
                 "rtl/coleco_llapi_profile.sv", "rtl/coleco_llapi_bridge.sv", "rtl/coleco_keypad_keyboard.sv"):
        assert qip.count("SYSTEMVERILOG_FILE " + path) == 1, path
    for path in ("rtl/savestate.sv", "rtl/savestate_keys.sv"):
        assert qip.count("SYSTEMVERILOG_FILE " + path) == 1, path
    assert qip.count("SDC_FILE rtl/llapi_cdc.sdc") == 1
    assert not re.search(r"\b(force|release)\b", bridge)

    wires = between(source, "wire [6:0] llapi_user_out;", "assign {UART_RTS")
    wires += between(source, "wire [31:0] joy0, joy1;", "\n\nwire        ioctl_download;") + "\n"
    status_line = re.search(r"^wire \[127:0\] status_in = .*;$", source, re.M).group()
    routes = between(source, "wire [31:0] joy0_m", "\n\ncv_console console")
    keypad = between(source, "// OR into the existing keypad bit positions", "wire [0:19] keypad[2]")
    saves = between(source, "wire       ss_key_save", "\n\nsavestate_keys savestate_keys")
    emitted = '''// Generated from production ColecoVision.sv; do not edit.
module coleco_native_routes (
    input wire CLK_50M, clk_sys, reset, pll_locked, OSD_STATUS, vblank,
    input wire [127:0] status,
    input wire [10:0] ps2_key,
    input wire [31:0] joy_usb_0, joy_usb_1,
    input wire [6:0] USER_IN,
    output wire [6:0] USER_OUT,
    output wire [1:0] BUTTONS,
    output wire [31:0] joy0_result, joy1_result, game0, game1, save_joy,
    output wire [0:19] keypad0_result, keypad1_result,
    output wire [11:0] keyboard0, keyboard1,
    output wire [127:0] status_result,
    output wire [3:0] input0_result, input1_result,
    output wire [1:0] connected_result, guide_result,
    output wire [7:0] guide_kind_result,
    output wire [15:0] menu_mask,
    output wire save_event, load_event, info_event, status_event,
    output wire [7:0] info_result,
    output wire [2:0] slot_result
);
'''
    # USB inputs are module ports in this fixture; keep the other declarations
    # and every extracted production expression/instance without translation.
    wires = wires.replace("wire [31:0] joy_usb_0, joy_usb_1;\n", "")
    emitted += wires + status_line + "\n"
    emitted += "assign BUTTONS = {1'b0, llapi_osd};\n"
    assert "assign BUTTONS    = {1'b0, llapi_osd};" in source
    emitted += instance(source, "coleco_llapi_bridge", "llapi_bridge")
    emitted += "wire [11:0] kb1_keys, kb2_keys;\n"
    emitted += instance(source, "coleco_keypad_keyboard", "keypad_keyboard")
    emitted += routes + "\n" + keypad + saves + "\n"
    emitted += instance(source, "savestate_keys", "savestate_keys")
    emitted += '''
assign joy0_result = joy0;
assign joy1_result = joy1;
assign game0 = joya;
assign game1 = joyb;
assign save_joy = joy_ss;
assign keypad0_result = keypad0;
assign keypad1_result = keypad1;
assign keyboard0 = kb1_keys;
assign keyboard1 = kb2_keys;
assign status_result = status_in;
assign input0_result = llapi_input_0;
assign input1_result = llapi_input_1;
assign connected_result = llapi_connected;
assign guide_result = llapi_guide_connected;
assign guide_kind_result = llapi_guide_state;
assign menu_mask = {8'd0, llapi_guide_state};
assign save_event = ss_key_save;
assign load_event = ss_key_load;
assign info_event = ss_info_req;
assign status_event = ss_status_upd;
assign info_result = ss_info;
assign slot_result = ss_slot;
endmodule
'''
    destination.write_text(emitted)
    return {"upstream": UPSTREAM, "llapi_parent": LLAPI_PARENT,
            "reviewed_qsf_change": "Only LAST_QUARTUS_VERSION Standard-to-Lite; every other upstream QSF byte preserved",
            "native_tail_sha256": hashlib.sha256(source[source.index(reset):].encode()).hexdigest(),
            "native_files_compared": native_files,
            "canonical_files_compared": list(CANONICAL),
            "generated_sha256": hashlib.sha256(emitted.encode()).hexdigest()}
