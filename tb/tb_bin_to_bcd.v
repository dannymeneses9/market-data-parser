`timescale 1ns/1ps
module tb_bin_to_bcd;

/// define clk, rst
reg clk = 0, rst = 1;
always #5 clk = ~clk;

/// instantiate design
reg start = 0;
reg [31:0] bin = 0;
wire [39:0] bcd;
wire done;
bin_to_bcd dut (.clk(clk), .rst(rst), .start(start), .bin(bin), .bcd(bcd), .done(done));

/// 

integer errors = 0;
task check(input [63:0] got, input [63:0] exp);
  if (got !== exp) begin
    $display("FAIL t=%0t: got %h, expected %h", $time, got, exp);
    errors = errors + 1;
  end
endtask

// start a conversion, then check the result after 32 shifts
task convert(input [31:0] value, input [39:0] expected);
begin
  @(negedge clk); bin = value; start = 1;
  @(negedge clk); start = 0;
  repeat (31) @(negedge clk);
  check(done, 0);                          // not finished yet
  @(negedge clk);
  check(done, 1); check(bcd, expected);    // finished
  @(negedge clk);
  check(done, 0); check(bcd, expected);    // the pulse ends, the result stays
end
endtask

initial begin
  $dumpfile("build/wave.vcd");
  $dumpvars(0, tb_bin_to_bcd);
  #20 rst = 0;

  /// stimulus and check() calls

  convert(1502500, 40'h0001502500);
  convert(0000000, 40'h0000000000);
  convert(0130000, 40'h0000130000);
  convert(4100500, 40'h0004100500);
  convert(32'd4294967295, 40'h4294967295);

  /// 

  if (errors == 0) $display("PASS");
  else $display("FAILED with %0d errors", errors);
  $finish;
end

endmodule