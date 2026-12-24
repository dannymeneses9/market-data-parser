module seven_seg #(parameter CLKS_PER_DIGIT = 100_000) (
    input wire clk, rst,
    input [15:0] digits,
    output reg [6:0] seg,
    output reg dp,
    output reg [3:0] an
);

reg [$clog2(CLKS_PER_DIGIT) - 1:0] count = 0;
reg [1:0] sel;
reg [3:0] digit;
always @(posedge clk) begin
    if (rst) begin
        count <= 0;
        sel <= 0;
    end else if (count == CLKS_PER_DIGIT - 1) begin
        count <= 0;
        sel <= sel + 1;
    end else begin
        count <= count + 1;
    end
end

always @(*) begin
    case (sel)
    0: begin an = 4'b1110; digit = digits [3:0]; end
    1: begin an = 4'b1101; digit = digits [7:4]; end
    2: begin an = 4'b1011; digit = digits [11:8]; end
    3: begin an = 4'b0111; digit = digits [15:12]; end
    endcase

    dp = (sel != 1);

    case (digit)
    0: seg = 7'b1000000;
    1: seg = 7'b1111001;
    2: seg = 7'b0100100;
    3: seg = 7'b0110000;
    4: seg = 7'b0011001;
    5: seg = 7'b0010010;
    6: seg = 7'b0000010;
    7: seg = 7'b1111000;
    8: seg = 7'b0000000;
    9: seg = 7'b0011000;
    default: seg = 7'b1111111;
    endcase
end
endmodule