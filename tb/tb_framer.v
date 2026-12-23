`timescale 1ns/1ps
module tb_framer;

/// define clk, rst
reg clk = 0, rst = 1;
always #5 clk = ~clk;

/// instantiate design

reg [7:0] rx_data = 0;
reg rx_valid =0;
wire [7:0] msg_data;
wire [15:0] msg_pos;
wire msg_valid, msg_last;
framer dut (.clk(clk), .rst(rst), .rx_data(rx_data), .rx_valid(rx_valid), .msg_data(msg_data), .msg_pos(msg_pos), .msg_valid(msg_valid), .msg_last(msg_last));

/// 

integer errors = 0;
task check(input [31:0] got, input [31:0] exp);
  if (got !== exp) begin
    $display("FAIL t=%0t: got %0d, expected %0d", $time, got, exp);
    errors = errors + 1;
  end
endtask

// send one byte, then stop just after the clock edge
task send_byte(input [7:0] b);
begin
  @(negedge clk); rx_data = b; rx_valid = 1;
  @(posedge clk); #1;
end
endtask

// one clock with no new byte
task gap;
begin
  @(negedge clk); rx_valid = 0;
  @(posedge clk); #1;
end
endtask

initial begin
  $dumpfile("build/wave.vcd");
  $dumpvars(0, tb_framer);
  #20 rst = 0;

  /// stimulus and check() calls

  // 3-byte message
  send_byte(8'h00); check(msg_valid, 0);
  send_byte(8'h03); check(msg_valid, 0);
  send_byte(8'h4B); check(msg_valid, 1); check(msg_data, 8'h4B); check(msg_pos, 0); check(msg_last, 0);
  send_byte(8'h3A); check(msg_valid, 1); check(msg_data, 8'h3A); check(msg_pos, 1); check(msg_last, 0);
  send_byte(8'hC5); check(msg_valid, 1); check(msg_data, 8'hC5); check(msg_pos, 2); check(msg_last, 1);

  gap; check(msg_valid, 0); check(msg_last, 0);

  // two messages in a row
  send_byte(8'h00);
  send_byte(8'h01);
  send_byte(8'h4B); check(msg_pos, 0);

  gap; check(msg_valid, 0); check(msg_last, 0);

  // zero length then normal
  send_byte(8'h00);
  send_byte(8'h00);
  send_byte(8'h00);
  send_byte(8'h01);
  send_byte(8'h4B); check(msg_pos, 0); check(msg_last, 1);

  // gaps in the middle of a message
  gap;
  send_byte(8'h00); gap;
  send_byte(8'h02); gap;
  send_byte(8'h4B); check(msg_valid, 1); check(msg_pos, 0); check(msg_last, 0);
  gap; check(msg_valid, 0);
  send_byte(8'h3A); check(msg_valid, 1); check(msg_pos, 1); check(msg_last, 1);

  /// 

  if (errors == 0) $display("PASS");
  else $display("FAILED with %0d errors", errors);
  $finish;
end

endmodule