// SPDX-License-Identifier: GPL-2.0-or-later
// Raw reports cross atomically. Manual settings and decoding share clk_core;
// identity is never a separately synchronized selector or a profile write.
module coleco_llapi_bridge (
    input wire clk_50, clk_core,
    input wire reset, osd_open, vblank,
    input wire [3:0] profile_0, profile_1,
    input wire [6:0] user_in,
    output wire [6:0] user_out,
    input wire [31:0] usb0, usb1,
    output wire [31:0] joystick0, joystick1,
    output wire osd_chord,
    output wire [1:0] connected,
    output wire [1:0] guide_connected,
    output wire [7:0] guide_state
);
    wire [1:0] latch_out, data_out, core_osd;
    wire [31:0] composed [0:1];
    // The top-level mux releases every pin when both inputs are USB.
    assign user_out = {1'b1, data_out[1], latch_out[1], 1'b1,
                       osd_open, data_out[0], latch_out[0]};
    assign joystick0 = composed[0];
    assign joystick1 = composed[1];
    assign osd_chord = |core_osd;

    // Four bits encode each Guide row within the native 16-bit menu mask.
    // These are display states, independent of the manually selected profile.
    function automatic [3:0] guide_kind(input [7:0] kind);
        case (kind)
            8'd1: guide_kind = 4'd2;   // Coleco
            8'd34: guide_kind = 4'd3;  // Coleco SAC
            8'd11: guide_kind = 4'd4;  // Jaguar
            8'd47: guide_kind = 4'd5;  // SNES NTT
            8'd6: guide_kind = 4'd6;   // Atari 5200
            8'd14: guide_kind = 4'd7;  // Intellivision
            8'd43: guide_kind = 4'd8;  // Atari keypad
            8'd4: guide_kind = 4'd9;   // Atari 7800
            default: guide_kind = 4'd10; // Other valid LLAPI report
        endcase
    endfunction

    genvar p;
    generate for (p = 0; p < 2; p = p + 1) begin : port
        wire [3:0] selection = p == 0 ? profile_0 : profile_1;
        wire selected = selection >= 1 && selection <= 9;
        wire reset_request = reset || osd_open || !selected;
        (* async_reg = "true" *) reg [1:0] source_reset = 2'b11;
        (* async_reg = "true" *) reg [1:0] core_reset = 2'b11;
        always @(posedge clk_50 or posedge reset_request)
            if (reset_request) source_reset <= 2'b11;
            else source_reset <= {source_reset[0], 1'b0};
        always @(posedge clk_core or posedge reset_request)
            if (reset_request) core_reset <= 2'b11;
            else core_reset <= {core_reset[0], 1'b0};

        (* async_reg = "true" *) reg vblank_meta, vblank_sync;
        always @(posedge clk_50 or posedge source_reset[1])
            if (source_reset[1]) begin vblank_meta <= 0; vblank_sync <= 0; end
            else begin vblank_meta <= vblank; vblank_sync <= vblank_meta; end

        wire [31:0] raw_buttons;
        wire [71:0] raw_analog;
        wire [7:0] raw_type;
        wire report_valid, report_update, core_valid, supported;
        wire [47:0] core_sample;
        wire [19:0] mapped, mask;
        wire mapped_osd;
        wire [31:0] usb = p == 0 ? usb0 : usb1;
        llapi_controller_port #(.EXTENDED_POLL_ACK(p == 0)) driver (
            .CLK_50M(clk_50), .ENABLE(!source_reset[1]), .LLAPI_SYNC(vblank_sync),
            .IO_LATCH_IN(user_in[p*4]), .IO_LATCH_OUT(latch_out[p]),
            .IO_DATA_IN(user_in[p*4+1]), .IO_DATA_OUT(data_out[p]),
            .LLAPI_BUTTONS(raw_buttons), .LLAPI_ANALOG(raw_analog),
            .LLAPI_TYPE(raw_type), .LLAPI_EN(), .LLAPI_MODES(),
            .LLAPI_VALID(report_valid), .LLAPI_UPDATE(report_update)
        );
        // Exactly the consumed raw fields: type8, buttons20, main X/Y16, HAT4.
        // Their identity, validity and data are delivered as one 48-bit report.
        llapi_snapshot_cdc #(.WIDTH(48)) mailbox (
            .src_clk(clk_50), .src_reset(source_reset[1]),
            .src_valid(report_valid), .src_update(report_update),
            .src_data({raw_type, raw_buttons[19:0], raw_analog[15:0], raw_buttons[27:24]}),
            .dst_clk(clk_core), .dst_reset(core_reset[1]),
            .dst_valid(core_valid), .dst_update(), .dst_data(core_sample)
        );
        coleco_llapi_profile profile (
            .profile(selection), .controller_type(core_sample[47:40]),
            .buttons({4'd0, core_sample[3:0], 4'd0, core_sample[39:20]}),
            .analog({56'd0, core_sample[19:4]}),
            .joystick(mapped), .owned(mask), .osd_chord(mapped_osd),
            .supported(supported)
        );
        assign connected[p] = core_valid && !core_reset[1] && supported;
        // Preserve all USB bits above the 20-bit Coleco word. While the native
        // USB Savestates modifier is held, its own D-pad must also reach the
        // unchanged savestate_keys route; LLAPI must not mask that D-pad.
        assign composed[p] = connected[p] && !usb[20]
            ? ((usb & ~{12'd0, mask}) | {12'd0, mapped}) : usb;
        assign core_osd[p] = connected[p] && !usb[20] && mapped_osd;

        // The Guide labels this observation as sampled before opening OSD.
        // It names the report even if the manual map rejects the detected ID.
        reg [3:0] last_report_kind = 4'd1;
        always @(posedge clk_core or posedge reset)
            if (reset) last_report_kind <= 4'd1;
            else if (!selected) last_report_kind <= 4'd1;
            else if (!osd_open) last_report_kind <= core_valid && !core_reset[1]
                ? guide_kind(core_sample[47:40]) : 4'd1;
        assign guide_state[p*4 +: 4] = selected ? last_report_kind : 4'd0;
        assign guide_connected[p] = selected && last_report_kind >= 4'd2;
    end endgenerate
endmodule
