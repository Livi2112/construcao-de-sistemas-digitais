/*
    Input should be as follows:
    x       xxxx
    dot     hex_value
*/

module hex_to_7seg (
    input  logic [4:0] in,
    output logic [7:0] seg_out
);

logic segments[6:0];

always_comb begin
    case(hex_in)
        5'h00: segments = 7'b1000000;
        5'h01: segments = 7'b1111001;
        5'h02: segments = 7'b0100100;
        5'h03: segments = 7'b0110000;
        5'h04: segments = 7'b0011001;
        5'h05: segments = 7'b0010010;
        5'h06: segments = 7'b0000010;
        5'h07: segments = 7'b1111000;
        5'h08: segments = 7'b0000000;
        5'h09: segments = 7'b0010000;
        5'h0A: segments = 7'b0001000;
        5'h0B: segments = 7'b1111110;
        5'h0C: segments = 7'b0111111;
        5'h0D: segments = 7'b1110111;
        5'h0E: segments = 7'b1111111;
        5'h0F: segments = 7'b0001110;
        default: segments = 7'b1111111;
    endcase

    assign seg_out = { ~hex_in[0], segments }
end

endmodule
