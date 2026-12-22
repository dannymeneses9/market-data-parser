module uart_rx #(parameter CLKS_PER_BIT = 868) (
    input wire clk,
    input wire rst,
    input wire rx,
    output reg [7:0] rx_data,
    output reg rx_valid,
    output reg framing_error
);

reg sync1, sync2;

reg [1:0] state;
localparam IDLE = 2'd0, START = 2'd1, DATA = 2'd2, STOP = 2'd3;

reg [$clog2(CLKS_PER_BIT)-1:0] count;
reg [2:0] index;

always @(posedge clk) begin
    sync1 <= rx;
    sync2 <= sync1;
    if (rst) begin
        state <= IDLE;
        count <= 0;
        index <= 0;
        rx_data <= 0;
        rx_valid <= 0;
        framing_error <= 0;
    end
    else begin
        rx_valid <= 0; framing_error <= 0;
        case (state)
        IDLE: begin
            count <= 0;
            if (sync2 == 0) state <= START;
        end
        START: if (count == CLKS_PER_BIT/2 - 1) begin
                count <= 0;
                if (sync2) state <= IDLE;
                else begin
                    state <= DATA;
                    index <= 0;
                end
        end else count <= count + 1;
        DATA: if (count == CLKS_PER_BIT - 1) begin
            count <= 0;
            rx_data[index] <= sync2;
            if (index == 7) state <= STOP;
            else index <= index + 1;
        end else count <= count + 1;
        STOP: if (count == CLKS_PER_BIT - 1) begin
            count <= 0;
            if (sync2 == 1) begin
                state <= IDLE;
                rx_valid <= 1;
            end else begin
            state <= IDLE;
            framing_error <= 1;
            end
        end else count <= count + 1;
        endcase
    end
end

endmodule