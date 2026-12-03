module bin_para_display (
    input  logic [3:0] s_in,
    output logic [7:0] s_out
);

always_comb begin
    case (s_in)
        4'd0: s_out = 8'b10000001;
        4'd1: s_out = 8'b11001111;
        4'd2: s_out = 8'b10010010;
        4'd3: s_out = 8'b10000110;
        4'd4: s_out = 8'b11001100;
        4'd5: s_out = 8'b10100100;
        4'd6: s_out = 8'b10100000;
        4'd7: s_out = 8'b10001111;
        4'd8: s_out = 8'b10000000;
        4'd9: s_out = 8'b10000100;
        4'd10: s_out = 8'b10110001;
        default: s_out = 8'b11111111;
    endcase
end

endmodule
