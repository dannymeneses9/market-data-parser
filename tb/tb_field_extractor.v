`timescale 1ns/1ps
module tb_field_extractor;

/// define clk, rst
reg clk = 0, rst = 1;
always #5 clk = ~clk;

/// instantiate design

// framer regs and wires
reg [7:0] rx_data = 0;
reg rx_valid =0;
wire [7:0] msg_data;
wire [15:0] msg_pos;
wire msg_valid, msg_last;

// extractor regs and wires
wire [7:0] msg_type, side;
wire [63:0] order_ref, stock;
wire [31:0] shares, price;
wire fields_valid;

framer dut (.clk(clk), .rst(rst), .rx_data(rx_data), .rx_valid(rx_valid), .msg_data(msg_data), .msg_pos(msg_pos), .msg_valid(msg_valid), .msg_last(msg_last));
field_extractor dut1 (.clk(clk), .rst(rst), .msg_data(msg_data), .msg_pos(msg_pos), .msg_valid(msg_valid), .msg_last(msg_last), .msg_type(msg_type), .side(side), 
.order_ref(order_ref), .stock(stock), .shares(shares), .price(price), .fields_valid(fields_valid));

/// 

integer errors = 0;
task check(input [63:0] got, input [63:0] exp);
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

// send the lowest n bytes of value, most significant byte first
task send_field(input [63:0] value, input integer n);
  integer i;
  for (i = n - 1; i >= 0; i = i - 1) send_byte(value[8*i +: 8]);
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
  $dumpvars(0, tb_field_extractor);
  #20 rst = 0;

  /// stimulus and check() calls

  send_field(36, 2);                  // length
  send_field("A", 1);                 // type
  send_field(13, 2);                  // stock locate
  send_field(0, 2);                   // tracking number
  send_field(64'd34200000000000, 6);  // timestamp
  send_field(74321, 8);               // reference
  send_field("B", 1);                 // side
  send_field(100, 4);                 // shares
  send_field("AAPL    ", 8);          // stock
  send_field(1502500, 4);             // price

  gap; check(fields_valid, 1);
  check(order_ref, 74321); check(msg_type, "A"); check(side, "B");
  check(shares, 100); check(stock, "AAPL    "); check(price, 1502500);
  gap; check(fields_valid, 0);

  send_field(36, 2);                    // length
  send_field("A", 1);                   // type
  send_field(13, 2);                    // stock locate
  send_field(0, 2);                     // tracking number
  send_field(64'd34200000000000, 6);    // timestamp
  send_field(64'h1122334455667788, 8);  // reference
  send_field("S", 1);                   // side
  send_field(32'h11223344, 4);                 // shares
  send_field("MSFT    ", 8);            // stock
  send_field(32'h12345678, 4);               // price

  gap; check(fields_valid, 1);
  check(order_ref, 64'h1122334455667788); check(side, "S");
  check(shares, 32'h11223344); check(stock, "MSFT    "); check(price, 32'h12345678);
  gap; check(fields_valid, 0);

  // execute
  send_field(31, 2);                  // length
  send_field("E", 1);                 // type
  send_field(13, 2);                  // stock locate
  send_field(0, 2);                   // tracking number
  send_field(64'd34202000000000, 6);  // timestamp
  send_field(74321, 8);               // reference
  send_field(70000, 4);               // shares
  send_field(9001, 8);                // match number
  gap; check(fields_valid, 1);
  check(msg_type, "E"); check(order_ref, 74321); check(shares, 70000);
  check(side, 0); check(stock, 0); check(price, 0);
  gap; check(fields_valid, 0);

  // cancel
  send_field(23, 2);                  // length
  send_field("X", 1);                 // type
  send_field(13, 2);                  // stock locate
  send_field(0, 2);                   // tracking number
  send_field(64'd34202000000000, 6);  // timestamp
  send_field(74322, 8);               // reference
  send_field(70000, 4);               // shares
  gap; check(fields_valid, 1);
  check(msg_type, "X"); check(order_ref, 74322); check(shares, 70000);
  check(side, 0); check(stock, 0); check(price, 0);
  gap; check(fields_valid, 0);

  // delete
  send_field(19, 2);                  // length
  send_field("D", 1);                 // type
  send_field(13, 2);                  // stock locate
  send_field(0, 2);                   // tracking number
  send_field(64'd34202000000000, 6);  // timestamp
  send_field(74323, 8);               // reference
  gap; check(fields_valid, 1);
  check(msg_type, "D"); check(order_ref, 74323); check(shares, 0);
  check(side, 0); check(stock, 0); check(price, 0);
  gap; check(fields_valid, 0);

  // unknown type
  send_field(19, 2);                  // length
  send_field("Z", 1);                 // type
  send_field(13, 2);                  // stock locate
  send_field(0, 2);                   // tracking number
  send_field(64'd34202000000000, 6);  // timestamp
  send_field(74321, 8);               // reference
  gap; check(fields_valid, 0);

  /// 

  if (errors == 0) $display("PASS");
  else $display("FAILED with %0d errors", errors);
  $finish;
end

endmodule