/*
    Entrada:
    in[4]   = ponto decimal (1 = aceso)
    in[3:0] = codigo do digito
    Saida (ativa em 0): {DP, g, f, e, d, c, b, a}

    Codigos especiais:
    B = traco superior (ACIMA)     C = traco central (NORMAL)
    D = traco inferior (ABAIXO)    E = apagado
*/

module hex_to_7seg (
    input  logic [4:0] in,
    output logic [7:0] seg_out
);

logic [6:0] segments;

always_comb begin
    case (in[3:0])
        4'h0: segments = 7'b1000000;
        4'h1: segments = 7'b1111001;
        4'h2: segments = 7'b0100100;
        4'h3: segments = 7'b0110000;
        4'h4: segments = 7'b0011001;
        4'h5: segments = 7'b0010010;
        4'h6: segments = 7'b0000010;
        4'h7: segments = 7'b1111000;
        4'h8: segments = 7'b0000000;
        4'h9: segments = 7'b0010000;
        4'hA: segments = 7'b0001000;
        4'hB: segments = 7'b1111110;
        4'hC: segments = 7'b0111111;
        4'hD: segments = 7'b1110111;
        4'hE: segments = 7'b1111111;
        4'hF: segments = 7'b0001110;
        default: segments = 7'b1111111;
    endcase
end

assign seg_out = {~in[4], segments};

endmodule
