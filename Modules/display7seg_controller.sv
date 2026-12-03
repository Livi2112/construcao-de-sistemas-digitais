module controlador_display7seg (
    input logic clock,
    input logic  [31:0] digits,
    input logic  [7:0] dots,
    output logic [7:0] display,
    output logic [7:0] display_en
);

logic [2:0]count = 0;
logic [3:0]target_digit = 0;
logic dot = 1;

hex_to_7seg hex_to_7seg(
    .s_in({dot, target_digit}),
    .s_out(display)
);

decoder decoder(
    .s_in(count),
    .s_out(display_en)
);

always_ff@(posedge clock) begin
    count <= count + 1;
    target_digit <= digits[4*count+3:4*count];
    dot <= dots[count];
end

endmodule