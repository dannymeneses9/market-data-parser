module field_extractor (
input wire clk, rst,
input wire [7:0] msg_data, 
input wire [15:0] msg_pos,
input wire msg_valid, msg_last,
output reg [7:0] msg_type, side,
output reg [63:0] order_ref, stock,
output reg [31:0] shares, price,
output reg fields_valid
);

always @(posedge clk) begin
    if (rst) begin
        msg_type <= 0;
        side <= 0;
        order_ref <= 0;
        stock <= 0;
        shares <= 0;
        price <= 0;
        fields_valid <= 0;
    end else begin
        fields_valid <= 0;
        if (msg_valid) begin
            case (msg_pos)
            0: begin 
                msg_type <= msg_data;
                side <= 0; shares <= 0; stock <= 0; price <= 0;
            end
            11, 12, 13, 14, 15, 16, 17, 18: order_ref <= {order_ref[55:0], msg_data};
            default: ;
            endcase

            if (msg_type == "A") begin
                case (msg_pos)
                19: side <= msg_data;
                20, 21, 22, 23: shares <= {shares[23:0], msg_data};
                24, 25, 26, 27, 28, 29, 30, 31: stock <= {stock[55:0], msg_data};
                32, 33, 34, 35: price <= {price[23:0], msg_data};
                endcase
            end else if (msg_type == "E" || msg_type == "X") begin
                case (msg_pos)
                19, 20, 21, 22: shares <= {shares[23:0], msg_data};
                endcase
            end
            if (msg_last && (msg_type == "A" || msg_type == "E" || msg_type == "X" || msg_type == "D")) fields_valid <= 1;
        end
    end
end
endmodule