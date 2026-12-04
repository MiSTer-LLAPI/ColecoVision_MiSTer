// SPDX-License-Identifier: GPL-2.0-or-later
// Coleco's native input word: R,L,D,U,Fire1,Fire2,*,#,0..9,Purple,Blue.
// Manual profile numbers match the OSD, not the detected controller identity.
// Identity validates a named map but never changes the user's selection.
// Ownership is separate from buttons; missing controls use same-player USB.
module coleco_llapi_profile (
    input wire [3:0] profile,
    input wire [7:0] controller_type,
    input wire [31:0] buttons,
    input wire [71:0] analog,
    output reg [19:0] joystick,
    output reg [19:0] owned,
    output reg osd_chord,
    output reg supported
);
    always @* begin
        supported = 0;
        case (profile)
            4'd1: supported = controller_type == 8'd1;
            4'd2: supported = controller_type == 8'd34;
            4'd3: supported = controller_type == 8'd11;
            4'd4: supported = controller_type == 8'd47;
            4'd5: supported = controller_type == 8'd6;
            4'd6: supported = controller_type == 8'd14;
            4'd7: supported = controller_type == 8'd43;
            4'd8: supported = controller_type == 8'd4;
            4'd9: supported = controller_type != 8'h00 && controller_type != 8'hf1
                          && controller_type != 8'hfe && controller_type != 8'hff;
            default: begin end // USB or an invalid saved selection.
        endcase
        // Historical raw map, now chosen explicitly as Generic raw.
        joystick = {buttons[3:2], buttons[16:8], buttons[18],
                    buttons[19], buttons[17],
                    buttons[1] | buttons[7], buttons[0] | buttons[6],
                    buttons[27:24]};
        owned = 20'hfffff;
        osd_chord = buttons[26] && buttons[5] && buttons[0];
        case (profile)
            4'd1: begin // Coleco: two actions; USB supplies SAC extras.
                joystick[5:4] = buttons[1:0];
                joystick[19:18] = 0;
                owned[19:18] = 0;
            end
            4'd2: joystick[5:4] = buttons[1:0]; // SAC, digital actions only.
            4'd3: begin // Preserve the established Coleco Jaguar action map.
                joystick[4] = buttons[0]; // C -> Fire1
                joystick[5] = buttons[7]; // A -> Fire2
                joystick[18] = buttons[5]; // Pause -> Purple
                joystick[19] = buttons[4]; // Option -> Blue
            end
            4'd4: begin end // SNES NTT: keypad plus existing B/L,A/R,Y,X map.
            4'd5, 4'd6: begin
                joystick[0] = analog[7:0] > 8'd200;
                joystick[1] = analog[7:0] < 8'd50;
                joystick[2] = analog[15:8] > 8'd200;
                joystick[3] = analog[15:8] < 8'd50;
                joystick[5:4] = buttons[1:0];
                joystick[19:18] = 0;
                owned[19:18] = 0;
                if (profile == 4'd6) begin
                    joystick[18] = buttons[2]; // Intv bottom-right -> Purple.
                    owned[18] = 1;
                end
            end
            4'd7: begin // Standalone Atari keypad: USB directions/actions.
                joystick[5:0] = 0;
                joystick[19:18] = 0;
                owned = 20'h3ffc0;
                osd_chord = 0;
            end
            4'd8: begin // Atari7800: two buttons and HAT, no numeric keypad.
                joystick = {14'd0, buttons[1:0], buttons[27:24]};
                owned = 20'h0003f;
                osd_chord = 0;
            end
            default: begin end
        endcase
        if (!supported) begin
            joystick = 0;
            owned = 0;
            osd_chord = 0;
        end
    end
endmodule
