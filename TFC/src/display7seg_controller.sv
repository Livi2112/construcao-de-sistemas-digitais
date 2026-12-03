// Multiplexacao dos 8 displays. Anodos e segmentos ativos em 0 (Nexys A7).
module display7seg_controller (
    input  logic        clock,
    input  logic [31:0] digits,
    input  logic [7:0]  dots,
    output logic [7:0]  display,
    output logic [7:0]  display_en
);

logic [2:0] count = 0;
logic [3:0] target_digit;
logic       dot;
logic [7:0] one_hot;

always_ff @(posedge clock) begin
    count <= count + 3'd1;
end

// Selecao combinacional: digito, ponto e anodo usam o mesmo indice
assign target_digit = digits[{count, 2'b00} +: 4];
assign dot          = dots[count];

hex_to_7seg u_hex_to_7seg (
    .in      ({dot, target_digit}),
    .seg_out (display)
);

decoder #(.IN_WIDTH(3)) u_decoder (
    .data_in  (count),
    .data_out (one_hot)
);

assign display_en = ~one_hot;

endmodule
