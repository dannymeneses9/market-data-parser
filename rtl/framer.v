module framer (
    input wire clk,
    input wire rst,
    input wire [7:0] rx_data,
    input wire rx_valid,
    output reg [7:0] msg_data,
    output reg [15:0] msg_pos,
    output reg msg_valid,
    output reg msg_last
);

localparam LEN_HI = 2'b00, LEN_LO = 2'b01, BODY = 2'b10;
reg [1:0] state;
reg [15:0] length, count;

always @(posedge clk) begin
    if (rst) begin
        msg_data <= 0;
        msg_pos <= 0;
        msg_valid <= 0;
        msg_last <= 0;
        length <= 0;
        count <= 0;
        state <= LEN_HI;
    end else begin
        msg_valid <= 0;
        msg_last <= 0;
        if (rx_valid) begin
            case (state)
            LEN_HI: begin
                length[15:8] <= rx_data;
                state <= LEN_LO;
            end
            LEN_LO: begin
                length[7:0] <= rx_data;
                count <= 0;
                if ({length[15:8], rx_data} == 16'd0) state <= LEN_HI;
                else state <= BODY;
            end
            BODY: begin
                msg_data <= rx_data;
                msg_pos <= count;
                msg_valid <= 1;
                if (count == length - 1) begin
                    msg_last <= 1;
                    state <= LEN_HI;
                end else begin
                    count <= count + 1;
                end
            end
            endcase
        end
    end
end
endmodule