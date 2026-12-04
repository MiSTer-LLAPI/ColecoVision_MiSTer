// SPDX-License-Identifier: GPL-2.0-or-later
// Actual production drivers, synthetic wire peers, coherent CDC and USB mux.
`timescale 1ps/1ps
module tb_serial_bridge #(
    parameter integer CORE_HALF_PS=11643
);
    reg clk_50=0,clk_core=0,reset=1,osd_open=0;
    always #10000 clk_50=!clk_50;
    always #(CORE_HALF_PS) clk_core=!clk_core;
    wire [6:0] user_out,user_in;
    wire p0_latch,p0_data,p1_latch,p1_data;
    assign user_in=user_out & {1'b1,p1_data,p1_latch,2'b11,p0_data,p0_latch};
    // Bits above the Coleco word must survive the USB mux unchanged.
    reg [31:0] usb0=32'ha00fffff,usb1=32'hc0055aa5;
    wire [31:0] joystick0,joystick1;
    wire osd_chord;
    coleco_llapi_bridge dut(.vblank(1'b0),.*);
    llapi_test_peer peer0(.clk(clk_50),.host_latch(user_out[0]),.host_data(user_out[1]),
        .release_latch(p0_latch),.release_data(p0_data));
    llapi_test_peer peer1(.clk(clk_50),.host_latch(user_out[4]),.host_data(user_out[5]),
        .release_latch(p1_latch),.release_data(p1_data));
    reg [31:0] previous0,previous1,next0,next1;
    reg pending0=0,pending1=0,monitor=0,allow_osd=0;
    integer atomic_checks=0,completed_reports=0;

    // Oracle uses the documented list of borrowed USB controls, not RTL masks.
    function automatic [31:0] wanted(input integer kind,input [19:0] value,input [31:0] usb);
        case(kind)
            0:wanted={usb[31:20],value}; // all native inputs present
            1:wanted={usb[31:18],value[17:0]}; // two SAC extras borrowed
            2:wanted={usb[31:19],value[18:0]}; // only Blue borrowed
            3:wanted={usb[31:18],value[17:6],usb[5:0]}; // keypad only
            4:wanted={usb[31:6],value[5:0]}; // Atari7800 gamepad only
            default:wanted=usb;
        endcase
    endfunction
    function automatic [103:0] frame(input [7:0] id,input [23:0] keys,
        input [7:0] x,input [7:0] y,input [7:0] hat);
        frame={hat,48'h808080808080,y,x,keys,id};
    endfunction
    always @(negedge clk_core) begin
        if(monitor && !reset && !osd_open) begin
            if(joystick0 !== previous0 && joystick0 !== usb0 && !(pending0 && joystick0===next0))
                $fatal(1,"P1 mixed old/new type or data: %h old%h next%h",joystick0,previous0,next0);
            if(joystick1 !== previous1 && joystick1 !== usb1 && !(pending1 && joystick1===next1))
                $fatal(1,"P2 mixed old/new type or data: %h old%h next%h",joystick1,previous1,next1);
            if(osd_chord && !allow_osd) $fatal(1,"Unexpected OSD chord");
            atomic_checks=atomic_checks+2;
        end
    end
    task automatic ticks(input integer n);repeat(n)@(negedge clk_50);endtask
    task automatic report0(input [103:0] payload,input integer kind,input [19:0] golden);
        next0=wanted(kind,golden,usb0);pending0=1;
        peer0.exchange(payload);#1;
        if(joystick0!==next0) $fatal(1,"P1 report %0d got%h wanted%h",payload[7:0],joystick0,next0);
        if(kind==5) begin
            if(dut.port[0].report_valid) $fatal(1,"P1 invalid status retained ownership");
        end else if(!dut.port[0].report_valid || dut.port[0].raw_type!==payload[7:0]
           || dut.port[0].raw_buttons[23:0]!==payload[31:8] || dut.port[0].raw_analog!==payload[103:32])
            $fatal(1,"P1 did not receive complete exact13-byte fixture");
        previous0=next0;pending0=0;completed_reports=completed_reports+1;
    endtask
    task automatic report1(input [103:0] payload,input integer kind,input [19:0] golden);
        next1=wanted(kind,golden,usb1);pending1=1;
        peer1.exchange(payload);#1;
        if(joystick1!==next1) $fatal(1,"P2 report %0d got%h wanted%h",payload[7:0],joystick1,next1);
        if(kind==5) begin
            if(dut.port[1].report_valid) $fatal(1,"P2 invalid status retained ownership");
        end else if(!dut.port[1].report_valid || dut.port[1].raw_type!==payload[7:0]
           || dut.port[1].raw_buttons[23:0]!==payload[31:8] || dut.port[1].raw_analog!==payload[103:32])
            $fatal(1,"P2 did not receive complete exact13-byte fixture");
        previous1=next1;pending1=0;completed_reports=completed_reports+1;
    endtask
    initial begin
        previous0=usb0;previous1=usb1;next0=usb0;next1=usb1;
        ticks(8);
        if(joystick0!==usb0 || joystick1!==usb1 || user_out[6:3]!==4'hf || user_out[1:0]!==2'b11)
            $fatal(1,"Reset did not select USB/release pins");
        reset=0;monitor=1;
        fork
            report0(frame(34,24'h00010f,128,128,1),0,20'hc0239);
            report1(frame(1,24'h080202,128,128,7),1,20'h004aa);
        join
        fork
            report0(frame(47,24'h020005,128,128,3),0,20'h40055);
            report1(frame(11,24'h0400b1,128,128,6),0,20'hc0132);
        join
        fork
            report0(frame(14,24'h000404,20,240,8),2,20'h40806);
            report1(frame(6,24'h080001,250,10,8),1,20'h00099);
        join
        fork
            report0(frame(43,24'h020021,0,255,4),3,20'h00040);
            report1(frame(4,24'h0ffff3,128,128,2),4,20'h00031);
        join
        fork
            report0(frame(27,24'h0000c0,128,128,16),0,20'h00030);
            report1(frame(20,24'h000101,128,128,255),0,20'h00210);
        join
        fork
            report0(frame(255,24'hffffff,0,0,4),5,0);
            report1(frame(0,24'h000003,128,128,8),5,0);
        join
        fork
            report0(frame(1,24'h000100,128,128,8),1,20'h00200);
            report1(frame(0,0,128,128,8),5,0);
        join
        ticks(900000);
        if(joystick0!==usb0 || joystick1!==usb1 || osd_chord)
            $fatal(1,"Disconnect timeout did not release all held inputs");
        previous0=usb0;previous1=usb1;
        fork
            report0(frame(0,0,128,128,8),5,0);
            report1(frame(47,24'h080001,128,128,8),0,20'h00090);
        join
        // A different identity followed by an aborted report must not remap
        // the previous controller's held buttons or retain its ownership.
        pending1=1;next1=usb1;
        peer1.prepare_status();peer1.status_bytes(frame(14,24'hffffff,0,0,8),2);
        ticks(60000);
        if(joystick1!==usb1 || dut.port[1].report_valid) $fatal(1,"Partial report retained ownership");
        previous1=usb1;pending1=0;
        allow_osd=1;
        report0(frame(47,24'h000021,128,128,4),0,20'h00014);
        if(!osd_chord) $fatal(1,"Valid historical OSD chord disappeared");
        osd_open=1;ticks(8);
        if(joystick0!==usb0 || joystick1!==usb1 || osd_chord || user_out!==7'h7f)
            $fatal(1,"OSD did not release both ports/pins");
        osd_open=0;allow_osd=0;previous0=usb0;previous1=usb1;
        fork
            report0(frame(43,24'h040000,0,0,0),3,20'h00100);
            report1(frame(34,0,128,128,8),0,0);
        join
        $display("PASS serial: %0d complete reports, %0d atomic port checks, bothports/8profiles/generic/ID0-rejection/abort-watchdog/timeout/OSD",completed_reports,atomic_checks);
        $finish;
    end
    initial begin #200000000000; $fatal(1,"Serial fixture timeout");end
endmodule
