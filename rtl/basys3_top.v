
module basys3_top (
    input clk,
    input btn_reset,
    input btn_capture,
    input btn_offload,

    input [7:0] signal_in,
    input [15:0] sw,

    output uart_tx_pin,
    output [15:0] led
);

    wire capture_done;
    wire offload_busy;
    wire offload_done;
    wire trigger_detected;
    wire [1:0] capture_state;
    wire [7:0] sampled_signal;

    logic_analyzer_top #(
        .UART_BAUD_RATE(115200)
    ) analyzer (
        .clk(clk),
        .rst(btn_reset),

        .signal_in(signal_in),
        .sample_rate(sw[2:0]),

        .trigger_channel(sw[5:3]),
        .trigger_edge(sw[6]),
        .trigger_mode(sw[7]),
        .trigger_pattern(sw[15:8]),
        .trigger_mask(8'hFF),

        .start_capture(btn_capture),
        .pre_trigger_count(17'd32768),

        .read_address(17'd0),
        .read_data(),

        .start_offload(btn_offload & capture_done),
        .uart_tx_pin(uart_tx_pin),
        .offload_busy(offload_busy),
        .offload_done(offload_done),

        .sampled_signal(sampled_signal),
        .trigger_detected(trigger_detected),
        .capture_enable(),
        .capture_done(capture_done),
        .capture_state(capture_state),
        .current_write_address(),
        .trigger_address()
    );

    // Display capture and communication status.
    assign led[7:0] = sampled_signal;
    assign led[8] = capture_done;
    assign led[9] = offload_busy;
    assign led[10] = offload_done;
    assign led[11] = trigger_detected;
    assign led[13:12] = capture_state;
    assign led[15:14] = 2'b00;

endmodule

