// SPDX-License-Identifier: GPL-2.0-or-later
// Two independent physical ports, composed with matching USB players before
// the core's existing player swap. No raw controller IDs cross clock domains.
module coleco_llapi_bridge (
    input wire clk_50, clk_core,
    input wire reset, osd_open, vblank,
    input wire [6:0] user_in,
    output wire [6:0] user_out,
    input wire [31:0] usb0, usb1,
    output wire [31:0] joystick0, joystick1,
    output wire osd_chord
);
    wire common_reset = reset | osd_open;
    (* async_reg = "true" *) reg [1:0] source_reset = 2'b11;
    (* async_reg = "true" *) reg [1:0] core_reset = 2'b11;
    always @(posedge clk_50 or posedge common_reset)
        if (common_reset) source_reset <= 2'b11;
        else source_reset <= {source_reset[0], 1'b0};
    always @(posedge clk_core or posedge common_reset)
        if (common_reset) core_reset <= 2'b11;
        else core_reset <= {core_reset[0], 1'b0};

    wire [1:0] latch_out, data_out, core_valid, core_osd;
    wire [31:0] composed [0:1];
    assign user_out = {1'b1, data_out[1], latch_out[1], 1'b1,
                       osd_open, data_out[0], latch_out[0]};
    assign joystick0 = composed[0];
    assign joystick1 = composed[1];
    assign osd_chord = |core_osd;

    genvar p;
    generate for (p = 0; p < 2; p = p + 1) begin : port
        wire [31:0] raw_buttons;
        wire [71:0] raw_analog;
        wire [7:0] raw_type;
        wire enabled, report_valid, report_update;
        reg legacy_activity;
        always @(posedge clk_50 or posedge source_reset[1]) begin
            if (source_reset[1]) legacy_activity <= 0;
            else if (!report_valid || !enabled) legacy_activity <= 0;
            else if (|raw_buttons) legacy_activity <= 1;
        end
        // Retain legacy Atari/type-0 activity detection within this connection.
        // An empty type-0 report alone cannot displace USB, and a disconnect or
        // controller identity change clears the activity history.
        wire accepted = report_valid && enabled && raw_type != 8'hff
                     && (raw_type != 0 || legacy_activity || |raw_buttons);
        wire [19:0] mapped, mask;
        wire mapped_osd;
        wire [40:0] core_sample;
        wire [31:0] usb = p == 0 ? usb0 : usb1;
        llapi_controller_port #(.EXTENDED_POLL_ACK(p == 0)) driver (
            .CLK_50M(clk_50), .ENABLE(!source_reset[1]), .LLAPI_SYNC(vblank),
            .IO_LATCH_IN(user_in[p*4]), .IO_LATCH_OUT(latch_out[p]),
            .IO_DATA_IN(user_in[p*4+1]), .IO_DATA_OUT(data_out[p]),
            .LLAPI_BUTTONS(raw_buttons), .LLAPI_ANALOG(raw_analog),
            .LLAPI_TYPE(raw_type), .LLAPI_EN(enabled), .LLAPI_MODES(),
            .LLAPI_VALID(report_valid), .LLAPI_UPDATE(report_update)
        );
        coleco_llapi_profile profile (
            .controller_type(raw_type), .buttons(raw_buttons), .analog(raw_analog),
            .joystick(mapped), .owned(mask), .osd_chord(mapped_osd)
        );
        llapi_snapshot_cdc #(.WIDTH(41)) mailbox (
            .src_clk(clk_50), .src_reset(source_reset[1]),
            .src_valid(accepted), .src_update(report_update),
            .src_data({mapped_osd, mask, mapped}),
            .dst_clk(clk_core), .dst_reset(core_reset[1]),
            .dst_valid(core_valid[p]), .dst_update(), .dst_data(core_sample)
        );
        assign composed[p] = core_valid[p]
            ? ((usb & ~{12'd0, core_sample[39:20]}) | {12'd0, core_sample[19:0]})
            : usb;
        assign core_osd[p] = core_valid[p] && core_sample[40];
    end endgenerate
endmodule
