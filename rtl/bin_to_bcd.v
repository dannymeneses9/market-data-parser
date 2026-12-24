module bin_to_bcd (
    input wire clk, rst,
    input wire start,
    input wire [31:0] bin,
    output reg [39:0] bcd,
    output reg done
);

reg [39:0] adj;
integer i;
always @(*) begin
    adj = bcd;
    for (i = 0; i < 10; i = i + 1)
        if (bcd[4*i +: 4] >= 5) adj[4*i +: 4] = bcd[4*i +: 4] + 3;
end

reg [31:0] shift;
reg [5:0] count;
reg busy;
always @(posedge clk) begin
    if (rst) begin
        bcd <= 0;
        done <= 0;
        busy <= 0;
        shift <= 0;
        count <= 0;
    end else begin
        done <= 0;
        if (start) begin
            shift <= bin;
            bcd <= 0;
            count <= 0;
            busy <= 1;
        end else if (busy) begin
            {bcd, shift} <= {adj[38:0], shift, 1'b0};
            count <= count + 1;
            if (count == 31) begin
                busy <= 0;
                done <= 1;
            end
        end
    end
end

endmodule