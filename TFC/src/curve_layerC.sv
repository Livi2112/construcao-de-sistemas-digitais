// Camada da curva: diz se o pixel atual faz parte do traço da temperatura.
module curve_layer #(
    parameter int GRAPH_X0      = 64,  // múltiplo de SAMPLE_PIXELS
    parameter int SAMPLE_PIXELS = 4,   // largura de cada amostra em pixels (potência de 2)
    parameter int THICK         = 2
        // espessura do traço em pixels
)(
    input  logic        clock,
    input  logic        rotate,        // o anel avançou uma coluna
    input  logic [9:0]  pixel_x,
    input  logic [9:0]  pixel_y,
    input  logic        in_graph,
    input  logic        sample_valid,  // amostra da coluna atual (vem do ring_buffer)
    input  logic [9:0]  sample_temp,
    output logic        in_curve
);
    localparam int GRAPH_H  = 256;
    localparam int GRAPH_Y1 = 160 + GRAPH_H - 1;
    // altura (linha da tela) da amostra da coluna atual
    logic [9:0] y_cur;
    temp_to_y #(.GRAPH_Y1 (GRAPH_Y1), .GRAPH_H (GRAPH_H)) u_y (.temp(sample_temp), .y(y_cur));

    // altura da amostra da coluna anterior: guardada toda vez que o anel avança
    logic [9:0] y_prev;
    logic       prev_ok;
    always_ff @(posedge clock) begin
        if (rotate) begin
            y_prev  <= y_cur;
            prev_ok <= sample_valid;
        end
    end

    // 1º pixel de cada grupo de SAMPLE_PIXELS (GRAPH_X0 é múltiplo, então bastam os bits baixos)
    logic first_px;
    assign first_px = (pixel_x[1:0] == 2'b00);

    // na 1ª coluna não existe "anterior" (o que está guardado é da última coluna da linha de cima)
    logic has_prev;
    assign has_prev = prev_ok && (pixel_x >= GRAPH_X0 + SAMPLE_PIXELS);

    // faixa de linhas a pintar: só a altura atual, ou do anterior até a atual no 1º pixel do grupo
    logic [9:0] y_lo, y_hi;
    always_comb begin
        y_lo = y_cur;
        y_hi = y_cur;
        if (has_prev && first_px) begin
            if (y_prev < y_cur) y_lo = y_prev;
            else                y_hi = y_prev;
        end
    end

    assign in_curve = in_graph && sample_valid &&
                      (pixel_y >= y_lo) && (pixel_y <= y_hi + (THICK - 1));

endmodule
