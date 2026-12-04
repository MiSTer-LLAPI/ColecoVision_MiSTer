// SPDX-License-Identifier: GPL-2.0-or-later
`timescale 1ns/1ps
module tb_profiles;
    reg [3:0] profile=0;
    reg [7:0] controller_type=0;
    reg [31:0] buttons=0;
    reg [71:0] analog=72'hff8080808080808080;
    wire [19:0] joystick,owned;
    wire osd_chord,supported;
    coleco_llapi_profile dut(.*);
    integer checks=0;
    reg [19:0] wanted;
    function automatic integer type_number(input integer index);
        case(index)
            0:type_number=1; 1:type_number=34; 2:type_number=11; 3:type_number=47;
            4:type_number=6; 5:type_number=14; 6:type_number=43; default:type_number=4;
        endcase
    endfunction
    // Enumerate the named Coleco controls expected from a single physical key.
    function automatic [19:0] expected_press(input integer kind,input integer button_index);
        reg [19:0] answer;
        answer=0;
        if (kind!=4 && button_index>=8 && button_index<=16) answer[button_index+1]=1;
        if (kind!=4 && button_index==17) answer[6]=1;
        if (kind!=4 && button_index==18) answer[8]=1;
        if (kind!=4 && button_index==19) answer[7]=1;
        case(kind)
            1,6,4: begin
                if(button_index==0) answer[4]=1;
                if(button_index==1) answer[5]=1;
            end
            34: begin
                if(button_index==0) answer[4]=1;
                if(button_index==1) answer[5]=1;
                if(button_index==2) answer[18]=1;
                if(button_index==3) answer[19]=1;
            end
            11: begin
                if(button_index==0) answer[4]=1;
                if(button_index==7) answer[5]=1;
                if(button_index==5) answer[18]=1;
                if(button_index==4) answer[19]=1;
            end
            47: begin
                if(button_index==0 || button_index==6) answer[4]=1;
                if(button_index==1 || button_index==7) answer[5]=1;
                if(button_index==2) answer[18]=1;
                if(button_index==3) answer[19]=1;
            end
            14: begin
                if(button_index==0) answer[4]=1;
                if(button_index==1) answer[5]=1;
                if(button_index==2) answer[18]=1;
            end
        endcase
        expected_press=answer;
    endfunction
    function automatic [19:0] expected_ownership(input integer kind);
        case(kind)
            1,6:expected_ownership=20'h3ffff;
            14:expected_ownership=20'h7ffff;
            43:expected_ownership=20'h3ffc0;
            4:expected_ownership=20'h0003f;
            default:expected_ownership=20'hfffff;
        endcase
    endfunction
    initial begin
        for(integer kind=0;kind<8;kind=kind+1) begin
            profile=kind+1;
            controller_type=type_number(kind);
            for(integer b=0;b<24;b=b+1) begin
                buttons=32'd1<<b; #1;
                wanted=expected_press(controller_type,b);
                if(!supported || joystick!==wanted || owned!==expected_ownership(controller_type) || osd_chord)
                    $fatal(1,"type%0d raw%0d got%h/%h expected%h/%h",controller_type,b,joystick,owned,wanted,expected_ownership(controller_type));
                checks=checks+1;
            end
            buttons=32'h0f000000; #1;
            if(joystick[3:0] !== ((controller_type==6 || controller_type==14 || controller_type==43)?4'd0:4'hf))
                $fatal(1,"type%0d directional ownership",controller_type);
            checks=checks+1;
        end
        buttons=0;
        for(integer kind=0;kind<2;kind=kind+1) begin
            profile=kind?6:5;
            controller_type=kind?14:6;
            for(integer x=0;x<256;x=x+1) begin
                analog[7:0]=x;analog[15:8]=255-x;#1;
                if(joystick[0] !== (x>200) || joystick[1] !== (x<50)
                   || joystick[2] !== ((255-x)>200) || joystick[3] !== ((255-x)<50))
                    $fatal(1,"Axis boundary type%0d x%0d",controller_type,x);
                checks=checks+1;
            end
        end
        analog=72'hff8080808080808080;
        // The pre-existing generic map is now an explicit manual choice.
        profile=9;controller_type=27;buttons=32'h010000c0;#1;
        if(joystick!==20'h00031 || owned!==20'hfffff) $fatal(1,"Legacy SNES aliases changed");
        controller_type=8'hff;buttons='1;#1;
        if(supported || joystick!==0 || owned!==0 || osd_chord) $fatal(1,"Error identity leaked input");
        checks=checks+2;
        // Every identity under every saved selection: ID is a compatibility
        // check, never a request to change the selected physical map.
        for(integer selected=0;selected<16;selected=selected+1) begin
            profile=selected;
            for(integer id=0;id<256;id=id+1) begin
                controller_type=id;buttons=32'h010000c0;#1;
                if(supported !== ((selected>=1 && selected<=8 && id==type_number(selected-1)) ||
                   (selected==9 && id!=0 && id!=241 && id!=254 && id!=255)))
                    $fatal(1,"Manual compatibility profile%0d id%0d",selected,id);
                if(!supported && (joystick!==0 || owned!==0 || osd_chord))
                    $fatal(1,"Mismatched/manual-off input leaked profile%0d id%0d",selected,id);
                if(selected==9 && supported && (joystick!==20'h00031 || owned!==20'hfffff))
                    $fatal(1,"Generic raw changed map for detected ID%0d",id);
                checks=checks+1;
            end
        end
        $display("PASS profiles %0d checks: 8manualmaps/all24buttons/allaxisvalues/all256IDs/all16selections/generic",checks);
        $finish;
    end
endmodule
