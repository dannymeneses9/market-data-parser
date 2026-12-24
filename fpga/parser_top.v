module parser_top (
    input wire clk, btnC, RsRx,
    output reg [7:0] led,
    output wire [6:0] seg,
    output wire dp,
    output wire [3:0] an
);

wire rst, rx_valid, framing_error;
wire [7:0] rx_data;

debouncer #(.N(1_000_000)) btn_db (.clk(clk), .rst(1'b0), .btn_in(btnC), .btn_out(rst), .btn_rise());
uart_rx rx_inst (.rx(RsRx), .clk(clk), .rst(rst), .rx_data(rx_data), .rx_valid(rx_valid), .framing_error(framing_error));

wire [7:0] msg_data;
wire [15:0] msg_pos;
wire msg_valid, msg_last;

framer framer_inst (
    .clk(clk), .rst(rst),
    .rx_data(rx_data), .rx_valid(rx_valid),
    .msg_data(msg_data), .msg_pos(msg_pos),
    .msg_valid(msg_valid), .msg_last(msg_last)
);

wire [7:0] msg_type;
wire [31:0] price;
wire fields_valid;
field_extractor extractor_inst(
    .clk(clk), .rst(rst),
    .msg_data(msg_data), .msg_pos(msg_pos),
    .msg_valid(msg_valid), .msg_last(msg_last),
    .msg_type(msg_type), .side(), .order_ref(), .stock(),
    .shares(), .price(price), .fields_valid(fields_valid)
);

wire [39:0] bcd;
bin_to_bcd bcd_inst (.clk(clk), .rst(rst), .bin(price), .start(fields_valid && msg_type == "A"), .bcd(bcd));

seven_seg seg_inst (.clk(clk), .rst(rst), .digits(bcd[27:12]), .seg(seg), .dp(dp), .an(an));

always @(posedge clk)
    if (rst) led <= 8'd0;
    else if (fields_valid) led <= msg_type;
endmodule