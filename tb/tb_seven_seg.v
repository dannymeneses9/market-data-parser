`timescale 1ns/1ps
module tb_seven_seg;

/// define clk, rst
reg clk = 0, rst = 1;
always #5 clk = ~clk;

/// instantiate design
reg [15:0] digits = 16'h1502;
wire [6:0] seg;
wire dp;
wire [3:0] an;

seven_seg #(.CLKS_PER_DIGIT(4)) dut (
    .clk(clk), .rst(rst), .digits(digits), .seg(seg), .dp(dp), .an(an)
);
/// 

integer errors = 0;
task check(input [31:0] got, input [31:0] exp);
  if (got !== exp) begin
    $display("FAIL t=%0t: got %0d, expected %0d", $time, got, exp);
    errors = errors + 1;
  end
endtask

initial begin
  $dumpfile("build/wave.vcd");
  $dumpvars(0, tb_seven_seg);
  #20 rst = 0;

  /// stimulus and check() calls
  #1; check(an, 4'b1110); check(seg, 7'b0100100); check(dp, 1);   // 2
  repeat (4) @(negedge clk);
  check(an, 4'b1101); check(seg, 7'b1000000); check(dp, 0);       // 0
  repeat (4) @(negedge clk);
  check(an, 4'b1011); check(seg, 7'b0010010); check(dp, 1);       // 5
  repeat (4) @(negedge clk);
  check(an, 4'b0111); check(seg, 7'b1111001); check(dp, 1);       // 1
  repeat (4) @(negedge clk);
  check(an, 4'b1110); check(seg, 7'b0100100); check(dp, 1);       // 2

  digits = 16'h9876;
  #1; check(an, 4'b1110); check(seg, 7'b0000010); check(dp, 1);   // 6
  repeat (4) @(negedge clk);
  check(an, 4'b1101); check(seg, 7'b1111000); check(dp, 0);       // 7
  repeat (4) @(negedge clk);
  check(an, 4'b1011); check(seg, 7'b0000000); check(dp, 1);       // 8
  repeat (4) @(negedge clk);
  check(an, 4'b0111); check(seg, 7'b0011000); check(dp, 1);       // 9
  repeat (4) @(negedge clk);
  check(an, 4'b1110); check(seg, 7'b0000010); check(dp, 1);       // 6

  digits = 16'h0043;
  #1; check(an, 4'b1110); check(seg, 7'b0110000); check(dp, 1);   // 3
  repeat (4) @(negedge clk);
  check(an, 4'b1101); check(seg, 7'b0011001); check(dp, 0);       // 4
  repeat (4) @(negedge clk);
  check(an, 4'b1011); check(seg, 7'b1000000); check(dp, 1);       // 0
  repeat (4) @(negedge clk);
  check(an, 4'b0111); check(seg, 7'b1000000); check(dp, 1);       // 0
  repeat (4) @(negedge clk);
  check(an, 4'b1110); check(seg, 7'b0110000); check(dp, 1);       // 3

  /// 

  if (errors == 0) $display("PASS");
  else $display("FAILED with %0d errors", errors);
  $finish;
end

endmodule