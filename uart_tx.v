module uart_tx #(
    parameter CLK_FREQ = 100_000_000,
    parameter BAUD_RATE = 115200
)(
    input wire clk,
    input wire rst,
    input wire start,
    input wire [7:0] data_in,
    output reg tx,
    output reg busy,
    output reg done
);

    // Reduce the clock/baud ratio at elaboration to minimize phase width.
    function integer gcd;
        input integer a, b;
        integer rem;
        begin
            while (b != 0) begin
                rem = a % b;
                a = b;
                b = rem;
            end
            gcd = a;
        end
    endfunction

    localparam DIVISOR = gcd(CLK_FREQ, BAUD_RATE);
    localparam MODULUS = CLK_FREQ / DIVISOR;
    localparam STEP = BAUD_RATE / DIVISOR;
    localparam WIDTH = (MODULUS > 1) ? $clog2(MODULUS) : 1;
    localparam [WIDTH-1:0] LIMIT = MODULUS - STEP;

    localparam IDLE  = 2'd0;
    localparam START = 2'd1;
    localparam DATA  = 2'd2;
    localparam STOP  = 2'd3;

    reg [1:0] state;
    reg [WIDTH-1:0] phase;
    wire bit_tick = (phase >= LIMIT);
    reg [2:0] bit_index;
    reg [7:0] data_reg;

    always @(posedge clk) begin
        if (rst) begin
            state <= IDLE;
            tx <= 1'b1;
            busy <= 1'b0;
            done <= 1'b0;
            phase <= 0;
            bit_index <= 0;
            data_reg <= 0;
        end else begin
            done <= 1'b0;

            // Freeze phase during idle, including the start handshake.
            if (state != IDLE)
                phase <= bit_tick ? phase - LIMIT : phase + STEP;

            case (state)
                IDLE: begin
                    tx <= 1'b1;
                    busy <= 1'b0;

                    if (start) begin
                        data_reg <= data_in;
                        busy <= 1'b1;
                        state <= START;
                    end
                end

                START: begin
                    tx <= 1'b0;

                    if (bit_tick) begin
                        bit_index <= 0;
                        state <= DATA;
                    end
                end

                DATA: begin
                    tx <= data_reg[bit_index];

                    if (bit_tick) begin

                        if (bit_index == 7)
                            state <= STOP;
                        else
                            bit_index <= bit_index + 1;
                    end
                end

                STOP: begin
                    tx <= 1'b1;

                    if (bit_tick) begin
                        busy <= 1'b0;
                        done <= 1'b1;
                        state <= IDLE;
                    end
                end

                default: state <= IDLE;
            endcase
        end
    end

endmodule
