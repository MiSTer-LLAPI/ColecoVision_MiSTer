// SPDX-License-Identifier: GPL-2.0-or-later
// Production input instances and native savestate/keypad expressions are
// extracted from ColecoVision.sv by extract_native_routes.py before compilation.
`timescale 1ns/1ps
module tb_native_status;
    reg CLK_50M=0,clk_sys=0,reset=1,pll_locked=1,OSD_STATUS=0,vblank=0;
    always #10 CLK_50M=!CLK_50M;
    always #11 clk_sys=!clk_sys;
    reg [127:0] status=0;
    reg [10:0] ps2_key=0;
    reg [31:0] joy_usb_0=0,joy_usb_1=0;
    wire [6:0] USER_OUT,USER_IN;
    assign USER_IN=USER_OUT;
    wire [1:0] BUTTONS,connected_result,guide_result;
    wire [7:0] guide_kind_result;
    wire [31:0] joy0_result,joy1_result,game0,game1,save_joy;
    wire [0:19] keypad0_result,keypad1_result;
    wire [11:0] keyboard0,keyboard1;
    wire [127:0] status_result;
    wire [3:0] input0_result,input1_result;
    wire [15:0] menu_mask;
    wire save_event,load_event,info_event,status_event;
    wire [7:0] info_result;
    wire [2:0] slot_result;
    coleco_native_routes dut(.*);
    integer checks=0,saves=0,loads=0,infos=0,updates=0;
    integer old_saves,old_loads,old_infos;
    always @(negedge clk_sys) begin
        if(save_event) saves=saves+1;
        if(load_event) loads=loads+1;
        if(info_event) infos=infos+1;
        if(status_event) updates=updates+1;
    end
    task automatic ticks(input integer n);
        repeat(n) @(negedge clk_sys); #1;
    endtask
    task automatic key(input [8:0] code,input bit pressed);
        @(negedge clk_sys);ps2_key={!ps2_key[10],pressed,code};ticks(3);
    endtask
    function automatic [8:0] fcode(input integer slot);
        case(slot)
            0:fcode='h005;1:fcode='h006;2:fcode='h004;3:fcode='h00c;
            4:fcode='h003;5:fcode='h00b;6:fcode='h083;7:fcode='h00a;
        endcase
    endfunction
    initial begin
        ticks(5);reset=0;ticks(4);
        if(USER_OUT!==7'h7f || connected_result!==0 || BUTTONS!==0)
            $fatal(1,"Default USB inputs did not release physical port");
        // All saved selector encodings and every native slot. The native HPS
        // status composition may rewrite only the slot, never either profile.
        for(integer p0=0;p0<16;p0=p0+1)
            for(integer p1=0;p1<16;p1=p1+1)
                for(integer slot=0;slot<8;slot=slot+1) begin
                    status=128'h123456789abcdef0fedcba9800000000;
                    status[20:17]=p0;status[24:21]=p1;status[14:12]=slot;
                    ticks(3);
                    if(input0_result!==p0 || input1_result!==p1 || slot_result!==slot)
                        $fatal(1,"Native profile/slot routing %0d/%0d/%0d",p0,p1,slot);
                    if(status_result!=={status[127:15],slot_result,status[11:0]})
                        $fatal(1,"Native status update overwrote unrelated settings");
                    if(menu_mask[15:8]!==0) $fatal(1,"Guide exceeds its eight native mask bits");
                    if(guide_kind_result[3:0] !== ((p0>=1 && p0<=9)?4'd1:4'd0) ||
                       guide_kind_result[7:4] !== ((p1>=1 && p1<=9)?4'd1:4'd0))
                        $fatal(1,"Guide USB/no-report labels disagree with manual inputs");
                    checks=checks+1;
                end
        status=0;ticks(4);
        // Native swap and the bit20 Savestates modifier operate on full words.
        joy_usb_0=32'ha00a55a5;joy_usb_1=32'hc005aa5a;ticks(3);
        if(joy0_result!==joy_usb_0 || joy1_result!==joy_usb_1 ||
           game0!==joy_usb_0 || game1!==joy_usb_1 || save_joy!==0)
            $fatal(1,"Native USB word routing changed");
        status[3]=1;ticks(3);
        if(game0!==joy_usb_1 || game1!==joy_usb_0) $fatal(1,"Native player swap changed");
        status[3]=0;joy_usb_0=32'ha0100000;ticks(3);
        if(game0!==0 || game1!==joy_usb_1 || save_joy!==joy_usb_0)
            $fatal(1,"Native Savestates modifier was truncated");
        checks=checks+3;
        joy_usb_0=0;joy_usb_1=0;ticks(3);
        // Keyboard keypad stays with the logical player after joystick swap.
        key(9'h016,1);key(9'h049,1);
        if(keyboard0!==12'h002 || keyboard1!==12'h001 ||
           !keypad0_result[1] || !keypad1_result[0]) $fatal(1,"Native keyboard keypad route changed");
        status[3]=1;ticks(3);
        if(!keypad0_result[1] || !keypad1_result[0]) $fatal(1,"Keyboard incorrectly followed physical swap");
        OSD_STATUS=1;ticks(3);
        if(keyboard0!==0 || keyboard1!==0) $fatal(1,"Established keyboard OSD release lost");
        OSD_STATUS=0;status[3]=0;key(9'h016,0);key(9'h049,0);
        checks=checks+3;
        // Exercise the real upstream savestate_keys, including all eight F keys,
        // Shift save/load distinction and the native info message numbers.
        for(integer slot=0;slot<8;slot=slot+1) begin
            old_loads=loads;old_saves=saves;old_infos=infos;
            key(fcode(slot),1);
            if(loads!==old_loads+1 || saves!==old_saves || slot_result!==slot || infos<=old_infos ||
               info_result!==11+2*slot) $fatal(1,"Native F-key load/info slot%0d",slot);
            key(fcode(slot),0);
            key(9'h012,1);old_saves=saves;old_loads=loads;
            key(fcode(slot),1);
            if(saves!==old_saves+1 || loads!==old_loads || slot_result!==slot || info_result!==10+2*slot)
                $fatal(1,"Native Shift-F-key save/info slot%0d",slot);
            key(fcode(slot),0);key(9'h012,0);
            checks=checks+2;
        end
        // Menu slot and physical USB Save/Load combinations retain native logic.
        status[14:12]=3;ticks(3);
        if(slot_result!==3) $fatal(1,"Native menu slot selection changed");
        joy_usb_0=32'h00100001;ticks(3);
        if(slot_result!==4 || game0!==0 || save_joy!==joy_usb_0) $fatal(1,"Native USB slot right");
        joy_usb_0=32'h00100000;ticks(3);
        joy_usb_0=32'h00100002;ticks(3);
        if(slot_result!==3) $fatal(1,"Native USB slot left");
        joy_usb_0=32'h00100000;ticks(3);old_saves=saves;
        joy_usb_0=32'h00100004;ticks(3);
        if(saves!==old_saves+1) $fatal(1,"Native USB save direction");
        joy_usb_0=0;ticks(3);old_loads=loads;
        joy_usb_1=32'h00100008;ticks(3);
        if(loads!==old_loads+1 || game1!==0) $fatal(1,"Native P2 USB load direction");
        joy_usb_1=0;ticks(3);
        old_saves=saves;status[15]=1;ticks(3);
        if(saves!==old_saves+1) $fatal(1,"Native menu save");
        status[15]=0;ticks(3);old_loads=loads;status[16]=1;ticks(3);
        if(loads!==old_loads+1) $fatal(1,"Native menu load");
        status[16]=0;ticks(3);old_loads=loads;old_saves=saves;
        OSD_STATUS=1;key(fcode(0),1);key(fcode(0),0);
        if(saves!==old_saves || loads!==old_loads) $fatal(1,"Native OSD guard changed");
        OSD_STATUS=0;key(9'h022,1);reset=1;ticks(3);
        if(keyboard0!==0 || keyboard1!==0) $fatal(1,"Established keyboard reset release lost");
        checks=checks+9;
        $display("PASS native routes %0d checks:2048status/layoutcases/fullUSBbit20/swap/keypad/8savestates/Fkeys/Shift/menu/OSD/reset",checks);
        $finish;
    end
    initial begin #2000000;$fatal(1,"Native route fixture timeout");end
endmodule
