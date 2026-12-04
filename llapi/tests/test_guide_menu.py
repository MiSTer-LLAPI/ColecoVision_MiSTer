#!/usr/bin/env python3
"""Check every displayed Guide pair against the official repeated H/h semantics.

Primary parser: MiSTer-devel/Main_MiSTer at
5aed6c86986fb84eb2087ac7958750b94d952c8c, menu.cpp lines 2251-2259 and
2657-2665. Each H/h prefix contributes an OR hide condition and is consumed
by the same while loop before the page marker. No framework change is needed.
"""
import re

NAMES = ["USB selected", "No LLAPI report", "Coleco ID1", "Coleco SAC ID34",
         "Jaguar ID11", "SNES NTT ID47", "Atari 5200 ID6", "Intellivision ID14",
         "Atari keypad ID43", "Atari 7800 ID4", "Other LLAPI"]


def visible(entry, mask):
    hidden = False
    while entry[0] in "Hh":
        flag = bool(mask & (1 << int(entry[1])))
        hidden |= flag if entry[0] == "H" else not flag
        entry = entry[2:]
    return None if hidden else entry


def check(root):
    source = (root / "ColecoVision.sv").read_text()
    entries = re.findall(r'"((?:[Hh][0-7]){4}P2-,P[12]: [^";]+;)"', source)
    assert len(entries) == 22, "Guide must contain11 audited display states per port"
    for left in range(11):
        for right in range(11):
            expected = [f"P2-,P1: {NAMES[left]};", f"P2-,P2: {NAMES[right]};"]
            for upper in (0, 0xFF00):
                mask = upper | left | (right << 4)
                shown = [result for entry in entries if (result := visible(entry, mask))]
                assert shown == expected, (left, right, shown)
    assert "A native map requires its ID" not in source
    assert "Select the connected controller" in source
    assert "Sampled before OSD opened:" in source
    return "PASS Guide menu:121paired states/eightnames+IDs/Other/no-report/USB, official repeated H/h conditions, eight of16 native mask bits"
