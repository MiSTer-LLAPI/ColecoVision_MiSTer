// SPDX-License-Identifier: GPL-2.0-or-later
// Actual wire peers and the input path extracted from production ColecoVision.sv.
`timescale 1ps/1ps
module tb_serial_bridge #(parameter integer CORE_HALF_PS=11719);
    reg clk_50=0,clk_core=0,reset=1,osd_open=0,vblank=0;
    always #10000 clk_50=!clk_50;
    always #(CORE_HALF_PS) clk_core=!clk_core;
    reg [127:0] status=0;
    reg [10:0] ps2_key=0;
    wire [6:0] user_out,user_in;
    wire p0_latch,p0_data,p1_latch,p1_data;
    assign user_in=user_out & {1'b1,p1_data,p1_latch,2'b11,p0_data,p0_latch};
    reg [31:0] usb0=32'ha00fffff,usb1=32'hc0055aa5;
    wire [31:0] joystick0,joystick1,game0,game1,save_joy;
    wire [1:0] buttons,connected,guide;
    wire [7:0] guide_kind_result;
    wire [127:0] status_result;
    wire [3:0] input0_result,input1_result;
    wire [15:0] menu_mask;
    wire save_event,load_event,info_event,status_event;
    wire [7:0] info_result;
    wire [2:0] slot_result;
    wire osd_chord=buttons[0];
    coleco_native_routes dut(
        .CLK_50M(clk_50),.clk_sys(clk_core),.reset(reset),.pll_locked(1'b1),
        .OSD_STATUS(osd_open),.vblank(vblank),.status(status),.ps2_key(ps2_key),
        .joy_usb_0(usb0),.joy_usb_1(usb1),.USER_IN(user_in),.USER_OUT(user_out),
        .BUTTONS(buttons),.joy0_result(joystick0),.joy1_result(joystick1),
        .game0(game0),.game1(game1),.save_joy(save_joy),
        .keypad0_result(),.keypad1_result(),.keyboard0(),.keyboard1(),
        .status_result(status_result),.input0_result(input0_result),.input1_result(input1_result),
        .connected_result(connected),.guide_result(guide),.guide_kind_result(guide_kind_result),.menu_mask(menu_mask),
        .save_event(save_event),.load_event(load_event),.info_event(info_event),
        .status_event(status_event),.info_result(info_result),.slot_result(slot_result)
    );
    llapi_test_peer peer0(.clk(clk_50),.host_latch(user_out[0]),.host_data(user_out[1]),
        .release_latch(p0_latch),.release_data(p0_data));
    llapi_test_peer peer1(.clk(clk_50),.host_latch(user_out[4]),.host_data(user_out[5]),
        .release_latch(p1_latch),.release_data(p1_data));
    reg [31:0] previous0,previous1,next0,next1,held0,held1;
    reg [47:0] old_raw0=0,old_raw1=0,next_raw0=0,next_raw1=0;
    reg pending0=0,pending1=0,monitor=0,allow_osd=0;
    integer atomic_checks=0,completed_reports=0,checks=0,saves=0,loads=0;
    integer before_saves,before_loads;
    function automatic [31:0] wanted(input integer kind,input [19:0] value,input [31:0] usb);
        case(kind)
            0:wanted={usb[31:20],value};
            1:wanted={usb[31:18],value[17:0]};
            2:wanted={usb[31:19],value[18:0]};
            3:wanted={usb[31:18],value[17:6],usb[5:0]};
            4:wanted={usb[31:6],value[5:0]};
            default:wanted=usb;
        endcase
    endfunction
    function automatic [103:0] frame(input [7:0] id,input [23:0] keys,
        input [7:0] x,input [7:0] y,input [7:0] hat);
        frame={hat,48'h808080808080,y,x,keys,id};
    endfunction
    function automatic [3:0] hat_bits(input [7:0] hat);
        case(hat)
            0:hat_bits=8;1:hat_bits=9;2:hat_bits=1;3:hat_bits=5;
            4:hat_bits=4;5:hat_bits=6;6:hat_bits=2;7:hat_bits=10;
            default:hat_bits=0;
        endcase
    endfunction
    function automatic [47:0] raw_snapshot(input [103:0] payload);
        raw_snapshot={payload[7:0],payload[27:8],payload[47:32],hat_bits(payload[103:96])};
    endfunction
    function automatic bit invalid_id(input [7:0] id);
        invalid_id=(id==0 || id==241 || id==254 || id==255);
    endfunction
    function automatic [3:0] expected_guide(input [7:0] id);
        case(id)
            1:expected_guide=2;34:expected_guide=3;11:expected_guide=4;47:expected_guide=5;
            6:expected_guide=6;14:expected_guide=7;43:expected_guide=8;4:expected_guide=9;
            0,241,254,255:expected_guide=1;
            default:expected_guide=10;
        endcase
    endfunction
    always @(negedge clk_core) begin
        if(save_event) saves=saves+1;
        if(load_event) loads=loads+1;
        if(monitor && !reset && !osd_open) begin
            if(joystick0 !== previous0 && joystick0 !== usb0 && !(pending0 && joystick0===next0))
                $fatal(1,"P1 mixed old/new type or data:%h old%h next%h",joystick0,previous0,next0);
            if(joystick1 !== previous1 && joystick1 !== usb1 && !(pending1 && joystick1===next1))
                $fatal(1,"P2 mixed old/new type or data:%h old%h next%h",joystick1,previous1,next1);
            if(dut.llapi_bridge.port[0].core_valid && dut.llapi_bridge.port[0].core_sample!==old_raw0 &&
               !(pending0 && dut.llapi_bridge.port[0].core_sample===next_raw0)) $fatal(1,"P1 torn raw48 snapshot");
            if(dut.llapi_bridge.port[1].core_valid && dut.llapi_bridge.port[1].core_sample!==old_raw1 &&
               !(pending1 && dut.llapi_bridge.port[1].core_sample===next_raw1)) $fatal(1,"P2 torn raw48 snapshot");
            if(osd_chord && !allow_osd) $fatal(1,"Unexpected OSD chord");
            if(joystick0[31:20]!==usb0[31:20] || joystick1[31:20]!==usb1[31:20])
                $fatal(1,"USB high bits were truncated");
            atomic_checks=atomic_checks+4;
        end
    end
    task automatic ticks(input integer n);repeat(n)@(negedge clk_50);#1;endtask
    task automatic choose(input [3:0] p0,input [3:0] p1);
        monitor=0;osd_open=1;ticks(8);
        status[20:17]=p0;status[24:21]=p1;ticks(8);
        if(connected!==0) $fatal(1,"OSD did not invalidate selected reports");
        previous0=usb0;previous1=usb1;old_raw0=0;old_raw1=0;
        next0=usb0;next1=usb1;pending0=0;pending1=0;
        osd_open=0;monitor=1;
    endtask
    task automatic report0(input [103:0] payload,input integer kind,input [19:0] golden);
        next0=wanted(kind,golden,usb0);next_raw0=raw_snapshot(payload);pending0=1;
        peer0.exchange(payload);#1;
        if(joystick0!==next0) $fatal(1,"P1 report%0d got%h wanted%h",payload[7:0],joystick0,next0);
        if(invalid_id(payload[7:0])) begin
            if(dut.llapi_bridge.port[0].report_valid || connected[0]) $fatal(1,"P1 invalid identity retained ownership");
        end else if(!dut.llapi_bridge.port[0].report_valid || dut.llapi_bridge.port[0].raw_type!==payload[7:0] ||
            dut.llapi_bridge.port[0].raw_buttons[23:0]!==payload[31:8] || dut.llapi_bridge.port[0].raw_analog!==payload[103:32] ||
            dut.llapi_bridge.port[0].core_sample!==next_raw0) $fatal(1,"P1 complete raw report mismatch");
        if(guide_kind_result[3:0]!==expected_guide(payload[7:0])) $fatal(1,"P1 Guide identity mismatch");
        previous0=next0;old_raw0=next_raw0;pending0=0;completed_reports=completed_reports+1;
    endtask
    task automatic report1(input [103:0] payload,input integer kind,input [19:0] golden);
        next1=wanted(kind,golden,usb1);next_raw1=raw_snapshot(payload);pending1=1;
        peer1.exchange(payload);#1;
        if(joystick1!==next1) $fatal(1,"P2 report%0d got%h wanted%h",payload[7:0],joystick1,next1);
        if(invalid_id(payload[7:0])) begin
            if(dut.llapi_bridge.port[1].report_valid || connected[1]) $fatal(1,"P2 invalid identity retained ownership");
        end else if(!dut.llapi_bridge.port[1].report_valid || dut.llapi_bridge.port[1].raw_type!==payload[7:0] ||
            dut.llapi_bridge.port[1].raw_buttons[23:0]!==payload[31:8] || dut.llapi_bridge.port[1].raw_analog!==payload[103:32] ||
            dut.llapi_bridge.port[1].core_sample!==next_raw1) $fatal(1,"P2 complete raw report mismatch");
        if(guide_kind_result[7:4]!==expected_guide(payload[7:0])) $fatal(1,"P2 Guide identity mismatch");
        previous1=next1;old_raw1=next_raw1;pending1=0;completed_reports=completed_reports+1;
    endtask
    initial begin
        previous0=usb0;previous1=usb1;next0=usb0;next1=usb1;
        ticks(8);
        if(joystick0!==usb0 || joystick1!==usb1 || user_out!==7'h7f)
            $fatal(1,"Default USB/reset did not release all pins");
        reset=0;
        choose(2,1);
        fork report0(frame(34,24'h00010f,128,128,1),0,20'hc0239);
             report1(frame(1,24'h080202,128,128,7),1,20'h004aa); join
        choose(4,3);
        fork report0(frame(47,24'h020005,128,128,3),0,20'h40055);
             report1(frame(11,24'h0400b1,128,128,6),0,20'hc0132); join
        choose(6,5);
        fork report0(frame(14,24'h000404,20,240,8),2,20'h40806);
             report1(frame(6,24'h080001,250,10,8),1,20'h00099); join
        choose(7,8);
        fork report0(frame(43,24'h020021,0,255,4),3,20'h00040);
             report1(frame(4,24'h0ffff3,128,128,2),4,20'h00031); join
        // Repeat every named map on the other physical ACK wiring.
        choose(1,2);
        fork report0(frame(1,24'h080202,128,128,7),1,20'h004aa);
             report1(frame(34,24'h00010f,128,128,1),0,20'hc0239); join
        choose(3,4);
        fork report0(frame(11,24'h0400b1,128,128,6),0,20'hc0132);
             report1(frame(47,24'h020005,128,128,3),0,20'h40055); join
        choose(5,6);
        fork report0(frame(6,24'h080001,250,10,8),1,20'h00099);
             report1(frame(14,24'h000404,20,240,8),2,20'h40806); join
        choose(8,7);
        fork report0(frame(4,24'h0ffff3,128,128,2),4,20'h00031);
             report1(frame(43,24'h020021,0,255,4),3,20'h00040); join
        choose(9,9);
        fork report0(frame(27,24'h0000c0,128,128,16),0,20'h00030);
             report1(frame(20,24'h000101,128,128,255),0,20'h00210); join
        fork report0(frame(11,24'h000020,128,128,8),0,20'h00000);
             report1(frame(1,24'h000004,128,128,8),0,20'h40000); join
        if(input0_result!==9 || input1_result!==9) $fatal(1,"Detection changed generic selection");
        choose(3,1);
        fork report0(frame(1,24'hffffff,128,128,0),5,0);
             report1(frame(34,24'hffffff,128,128,7),5,0); join
        if(connected!==0 || guide!==3 || guide_kind_result!==8'h32 || input0_result!==3 || input1_result!==1)
            $fatal(1,"Wrong IDs selected profiles or were hidden from informational Guide");
        osd_open=1;ticks(8);
        if(guide_kind_result!==8'h32 || input0_result!==3 || input1_result!==1)
            $fatal(1,"OSD did not retain identified names with mismatched manual profiles");
        osd_open=0;
        fork report0(frame(11,24'h0400b1,128,128,6),0,20'hc0132);
             report1(frame(1,24'h080202,128,128,7),1,20'h004aa); join
        // Actual native USB save/slot controls while LLAPI owns both gamepads.
        held0=joystick0;held1=joystick1;monitor=0;
        usb0=32'ha5b00000;ticks(8);
        if(joystick0!==usb0 || game0!==0 || save_joy!==usb0 || joystick1!==held1)
            $fatal(1,"USB Savestates modifier/other player not preserved under LLAPI");
        usb0[0]=1;ticks(8);
        if(slot_result!==1 || joystick0[3:0]!==1) $fatal(1,"LLAPI masked native USB save-state D-pad");
        usb0[0]=0;ticks(8);before_saves=saves;usb0[2]=1;ticks(8);
        if(saves!==before_saves+1 || info_result!==12) $fatal(1,"Native save/info while LLAPI active");
        usb0=32'ha00fffff;ticks(8);usb1=32'hc0100000;ticks(8);
        before_loads=loads;usb1[3]=1;ticks(8);
        if(loads!==before_loads+1 || game1!==0 || joystick0!==held0)
            $fatal(1,"Native P2 USB load/other player while LLAPI active");
        usb1=32'hc0055aa5;ticks(8);previous0=held0;previous1=held1;monitor=1;
        checks=checks+5;
        fork report0(frame(255,24'hffffff,0,0,4),5,0);
             report1(frame(0,24'h000003,128,128,8),5,0); join
        fork report0(frame(241,24'hffffff,0,0,4),5,0);
             report1(frame(254,24'hffffff,128,128,8),5,0); join
        choose(1,4);
        fork report0(frame(1,24'h000100,128,128,8),1,20'h00200);
             report1(frame(47,24'h080001,128,128,8),0,20'h00090); join
        pending1=1;next1=usb1;
        peer1.prepare_status();peer1.status_bytes(frame(14,24'hffffff,0,0,8),2);
        ticks(60000);
        if(joystick1!==usb1 || dut.llapi_bridge.port[1].report_valid)
            $fatal(1,"Partial replacement retained ownership");
        previous1=usb1;pending1=0;
        ticks(900000);
        if(joystick0!==usb0 || joystick1!==usb1 || osd_chord || guide!==0)
            $fatal(1,"Disconnect timeout did not release held inputs/Guide");
        previous0=usb0;previous1=usb1;
        // After a long disconnect the host polls have independent phases.
        // Keep both external peers responding until both neutral snapshots are
        // actually valid at the destination, then open OSD at that observation.
        fork : live_reconnect
            begin forever report0(frame(1,0,128,128,8),1,0); end
            begin forever report1(frame(47,0,128,128,8),0,0); end
            begin
                wait(connected===3 && guide_kind_result===8'h52 &&
                     joystick0===wanted(1,0,usb0) && joystick1===wanted(0,0,usb1));
                if(joystick0===usb0 || joystick1===usb1) $fatal(1,"Valid neutral snapshot leaked USB game input");
                monitor=0;osd_open=1;
                disable live_reconnect;
            end
        join
        peer0.release_latch=1;peer0.release_data=1;
        peer1.release_latch=1;peer1.release_data=1;
        pending0=0;pending1=0;ticks(8);
        if(connected!==0 || guide!==3 || guide_kind_result!==8'h52 || menu_mask!==16'h52 || user_out!==7'h7f)
            $fatal(1,"Guide is not retained while protocol is paused");
        status[20:17]=0;ticks(8);
        if(guide!==2 || guide_kind_result!==8'h50 || input1_result!==4) $fatal(1,"Per-port USB selection affected other profile");
        previous0=usb0;previous1=usb1;old_raw0=0;old_raw1=0;osd_open=0;monitor=1;
        if(joystick0!==usb0 || joystick1!==usb1) $fatal(1,"OSD exit replayed invalidated report");
        report1(frame(47,24'h080001,128,128,8),0,20'h00090);
        if(user_out[1:0]!==2'b11 || connected!==2) $fatal(1,"Disabled physical port was active");
        choose(2,4);
        fork report0(frame(34,24'h00010f,128,128,1),0,20'hc0239);
             report1(frame(47,24'h080001,128,128,8),0,20'h00090); join
        reset=1;ticks(8);
        if(connected!==0 || guide!==0 || joystick0!==usb0 || joystick1!==usb1)
            $fatal(1,"Reset did not invalidate reports");
        previous0=usb0;previous1=usb1;old_raw0=0;old_raw1=0;reset=0;
        fork report0(frame(34,0,128,128,8),0,0);
             report1(frame(47,0,128,128,8),0,0); join
        vblank=1;ticks(8);
        if(!dut.llapi_bridge.port[0].vblank_sync || !dut.llapi_bridge.port[1].vblank_sync)
            $fatal(1,"Vblank not synchronized into50MHz transports");
        vblank=0;ticks(8);
        if(dut.llapi_bridge.port[0].vblank_sync || dut.llapi_bridge.port[1].vblank_sync)
            $fatal(1,"Vblank sync stuck");
        choose(4,7);allow_osd=1;
        fork report0(frame(47,24'h000021,128,128,4),0,20'h00014);
             report1(frame(43,24'h000021,128,128,4),3,0); join
        if(!osd_chord) $fatal(1,"Existing applicable OSD chord lost");
        monitor=0;usb0[20]=1;ticks(8);
        if(osd_chord) $fatal(1,"OSD chord masked native USB Savestates mode");
        usb0[20]=0;choose(0,15);allow_osd=0;ticks(8);
        if(user_out!==7'h7f || connected!==0 || guide!==0 || guide_kind_result!==0 || osd_chord)
            $fatal(1,"USB/invalid saved selection did not release pins and ownership");
        if(completed_reports<35 || atomic_checks<10000) $fatal(1,"Vacuous wire fixture");
        $display("PASS serial half%0dps: %0d complete reports, %0d atomic checks; bothports/8manualmaps/raw/mismatch/USBbit20/native-save/Guide/timeout/partial/reset/OSD",CORE_HALF_PS,completed_reports,atomic_checks);
        $finish;
    end
    initial begin #250000000000; $fatal(1,"Serial fixture timeout");end
endmodule
