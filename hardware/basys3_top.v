
module basys3_top #(
    parameter DEBOUNCE_CYCLES = 1000000
)(
    input clk,
    input btn_reset,
    input btn_capture,
    input btn_offload,
    input btn_pre_trigger,
    input btn_auto,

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

    reg [1:0] pre_trigger_select;
    reg [16:0] pre_trigger_count;
    reg auto_mode;

    wire capture_press;
    wire offload_press;
    wire pre_press;
    wire auto_press;

    reg capture_start;
    reg offload_start;

    reg transfer_pending;
    reg restart_pending;

    button_control #(DEBOUNCE_CYCLES) capture_button (
        clk, btn_reset, btn_capture, capture_press
    );

    button_control #(DEBOUNCE_CYCLES) offload_button (
        clk, btn_reset, btn_offload, offload_press
    );

    button_control #(DEBOUNCE_CYCLES) pre_button (
        clk, btn_reset, btn_pre_trigger, pre_press
    );

    button_control #(DEBOUNCE_CYCLES) auto_button (
        clk, btn_reset, btn_auto, auto_press
    );

    always @(*) begin
        case (pre_trigger_select)
            2'b00: pre_trigger_count = 17'd0;
            2'b01: pre_trigger_count = 17'd32768;
            2'b10: pre_trigger_count = 17'd65536;
            2'b11: pre_trigger_count = 17'd98304;
            default: pre_trigger_count = 17'd32768;
        endcase
    end

    always @(posedge clk) begin
        if (btn_reset) begin
            pre_trigger_select <= 2'b01;
            auto_mode <= 1'b0;
            capture_start <= 1'b0;
            offload_start <= 1'b0;
            transfer_pending <= 1'b0;
            restart_pending <= 1'b0;
        end
        else begin
            capture_start <= 1'b0;
            offload_start <= 1'b0;

            if (auto_press)
                auto_mode <= ~auto_mode;

            if (offload_done) begin
                transfer_pending <= 1'b0;
                restart_pending <= auto_mode;
            end

            if (!offload_busy && !transfer_pending &&
                !capture_start && !offload_start &&
                !offload_done && !auto_press) begin

                if (pre_press && !auto_mode &&
                    (capture_state == 2'b00 ||
                     capture_state == 2'b11)) begin

                    pre_trigger_select <=
                        pre_trigger_select + 2'd1;
                end

                else if (capture_state == 2'b00) begin
                    if (capture_press || auto_mode) begin
                        capture_start <= 1'b1;
                        restart_pending <= 1'b0;
                    end
                end

                else if (capture_state == 2'b11 &&
                         capture_done) begin

                    if (auto_mode && restart_pending) begin
                        capture_start <= 1'b1;
                        restart_pending <= 1'b0;
                    end

                    else if (offload_press || auto_mode) begin
                        offload_start <= 1'b1;
                        transfer_pending <= 1'b1;
                        restart_pending <= 1'b0;
                    end

                    else if (capture_press) begin
                        capture_start <= 1'b1;
                        restart_pending <= 1'b0;
                    end
                end
            end
        end
    end

    logic_analyzer_top #(
        .UART_BAUD_RATE(3000000)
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

        .start_capture(capture_start),
        .pre_trigger_count(pre_trigger_count),

        .read_address(17'd0),
        .read_data(),

        .start_offload(offload_start),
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

    assign led[7:0] = sampled_signal;
    assign led[8] = capture_done;
    assign led[9] = offload_busy;
    assign led[10] = offload_done;
    assign led[11] = auto_mode;
    assign led[13:12] = capture_state;
    assign led[15:14] = pre_trigger_select;

endmodule


module button_control #(
    parameter DEBOUNCE_CYCLES = 1000000
)(
    input clk,
    input rst,
    input button_in,
    output reg press
);

    (* ASYNC_REG = "TRUE" *) reg [1:0] sync;
    reg stable;
    reg [19:0] count;

    always @(posedge clk) begin
        if (rst) begin
            sync <= 2'b00;
            stable <= 1'b0;
            count <= 20'd0;
            press <= 1'b0;
        end
        else begin
            sync <= {sync[0], button_in};
            press <= 1'b0;

            if (sync[1] == stable)
                count <= 20'd0;

            else if (count == DEBOUNCE_CYCLES - 1) begin
                stable <= sync[1];
                count <= 20'd0;

                if (sync[1])
                    press <= 1'b1;
            end

            else
                count <= count + 20'd1;
        end
    end

endmodule
