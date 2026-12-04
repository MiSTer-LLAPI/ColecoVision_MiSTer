// SPDX-License-Identifier: GPL-2.0-or-later
`timescale 1ns/1ps
module tb_keyboard;
    reg clk=0, reset=1, enabled=1;
    reg [10:0] ps2_key=0;
    wire [11:0] p1_keys,p2_keys;
    always #5 clk=!clk;
    coleco_keypad_keyboard dut(.*);
    function automatic [8:0] scan(input integer n);
        case(n)
            0:scan='h022;1:scan='h016;2:scan='h01e;3:scan='h026;
            4:scan='h015;5:scan='h01d;6:scan='h024;7:scan='h01c;
            8:scan='h01b;9:scan='h023;10:scan='h01a;11:scan='h021;
            12:scan='h049;13:scan='h03e;14:scan='h046;15:scan='h045;
            16:scan='h043;17:scan='h044;18:scan='h04d;19:scan='h042;
            20:scan='h04b;21:scan='h04c;22:scan='h041;23:scan='h04a;
        endcase
    endfunction
    task automatic key(input [8:0] code,input bit pressed);
        @(negedge clk);ps2_key={!ps2_key[10],pressed,code};
        repeat(2) @(negedge clk);
    endtask
    initial begin
        repeat(3) @(negedge clk);reset=0;
        for(integer k=0;k<24;k=k+1) begin
            key(scan(k),1);
            if({p2_keys,p1_keys} !== (24'd1<<k)) $fatal(1,"Keyboard mapping %0d",k);
            key(scan(k),0);
            if({p2_keys,p1_keys} !== 0) $fatal(1,"Keyboard release %0d",k);
        end
        key(9'h116,1);
        if({p2_keys,p1_keys} !== 0) $fatal(1,"Extended scancode alias");
        key(scan(3),1);key(scan(22),1);
        if({p2_keys,p1_keys} !== ((24'd1<<3)|(24'd1<<22))) $fatal(1,"Two-player keys");
        enabled=0;repeat(2)@(negedge clk);enabled=1;
        if({p2_keys,p1_keys} !== 0) $fatal(1,"OSD did not release keys");
        key(scan(1),1);reset=1;repeat(2)@(negedge clk);
        if({p2_keys,p1_keys} !== 0) $fatal(1,"Reset did not release keys");
        $display("PASS keyboard:24keys/press/release/bothplayers/extended/OSD/reset");
        $finish;
    end
endmodule
