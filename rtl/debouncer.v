module debouncer #(parameter N = 4) (
    input wire clk,
    input wire rst, 
    input wire btn_in, 
    output reg btn_out,
    output reg btn_rise
    );


/*  synchronizer
- prevents metastability from reaching circuit
- no reset because the unknown value is replaced by btn_in  */
reg sync1, sync2;
always @(posedge clk) begin
    sync1 <= btn_in;
    sync2 <= sync1;
end

/*  counter
- counts cycles while sync2 differs from btn_out
- starts over when they match (bounce or glitch)
- updates btn_out after N cycles in a row of difference  */
reg [$clog2(N)-1:0] count;
always @(posedge clk) begin
    if (rst) begin
        count <= 0;
        btn_out <= 0;
    end else if (sync2 == btn_out) begin
        count <= 0;
    end else if (count == N - 1) begin
        btn_out <= sync2;
        count <= 0;
    end else begin
        count <= count + 1;
    end
end

/* edge detector */
reg btn_prev;
always @(posedge clk) begin
    btn_prev <= btn_out;
    btn_rise <= btn_out & ~btn_prev;
end
endmodule