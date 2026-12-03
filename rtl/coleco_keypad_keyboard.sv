// SPDX-License-Identifier: GPL-2.0-or-later
// Key bindings from MiSTer-devel/ColecoVision_MiSTer af4d36f, with explicit
// reset/OSD release. The keyboard follows logical players after joystick swap.
module coleco_keypad_keyboard (
    input wire clk, reset, enabled,
    input wire [10:0] ps2_key,
    output reg [11:0] p1_keys,
    output reg [11:0] p2_keys
);
    reg previous_toggle;
    always @(posedge clk) begin
        previous_toggle <= ps2_key[10];
        if (reset || !enabled) begin
            p1_keys <= 0;
            p2_keys <= 0;
        end else if (previous_toggle != ps2_key[10]) begin
            case (ps2_key[8:0])
                9'h016: p1_keys[1] <= ps2_key[9];
                9'h01e: p1_keys[2] <= ps2_key[9];
                9'h026: p1_keys[3] <= ps2_key[9];
                9'h015: p1_keys[4] <= ps2_key[9];
                9'h01d: p1_keys[5] <= ps2_key[9];
                9'h024: p1_keys[6] <= ps2_key[9];
                9'h01c: p1_keys[7] <= ps2_key[9];
                9'h01b: p1_keys[8] <= ps2_key[9];
                9'h023: p1_keys[9] <= ps2_key[9];
                9'h01a: p1_keys[10] <= ps2_key[9];
                9'h022: p1_keys[0] <= ps2_key[9];
                9'h021: p1_keys[11] <= ps2_key[9];
                9'h03e: p2_keys[1] <= ps2_key[9];
                9'h046: p2_keys[2] <= ps2_key[9];
                9'h045: p2_keys[3] <= ps2_key[9];
                9'h043: p2_keys[4] <= ps2_key[9];
                9'h044: p2_keys[5] <= ps2_key[9];
                9'h04d: p2_keys[6] <= ps2_key[9];
                9'h042: p2_keys[7] <= ps2_key[9];
                9'h04b: p2_keys[8] <= ps2_key[9];
                9'h04c: p2_keys[9] <= ps2_key[9];
                9'h041: p2_keys[10] <= ps2_key[9];
                9'h049: p2_keys[0] <= ps2_key[9];
                9'h04a: p2_keys[11] <= ps2_key[9];
                default: begin end
            endcase
        end
    end
endmodule
