module controlador_display7seg (
    input logic clock,
    input logic [31:0] digits,
    output logic [7:0] display,
    output logic [7:0] display_en
);

logic [2:0] count = 0;
logic [3:0] target_digit;
logic [7:0] display_en_inv;

assign target_digit = digits[count * 4 +: 4];
assign display_en = ~display_en_inv;

bin_para_display bin_para_display(
    .s_in(target_digit),
    .s_out(display)
);

decoder decoder(
    .s_in(count),
    .s_out(display_en_inv)
);

always_ff@(posedge clock) begin
    count <= count + 1;
end

endmodule