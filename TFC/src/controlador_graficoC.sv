module controlador_grafico
(
    input  logic        clock,
    input  logic        reset,
    input  logic        pixel_tick,
    input  logic        frame_tick,
    input  logic [9:0]  pixel_x,
    input  logic [9:0]  pixel_y,
    input  logic        temp_valid,   // pulso: nova leitura de temperatura
    input  logic [9:0]  temp_atual,   // décimos de °C
    input  logic [9:0]  temp_max,     // limite superior da histerese (linha vermelha)
    input  logic [9:0]  temp_min,     // limite inferior da histerese (linha ciano)
    input  logic [9:0]  temp_setp,    // set point (linha amarela)
    input  logic [9:0]  ext_min,      // menor temperatura medida desde o reset (texto)
    input  logic [9:0]  ext_max,      // maior temperatura medida desde o reset (texto)
    input  logic [1:0]  status,       // 00 NORMAL, 01 ABAIXO, 10 ACIMA
    input  logic [6:0]  time_min,     // tempo desde o reset: minutos (0 a 99)
    input  logic [5:0]  time_sec,     // tempo desde o reset: segundos (0 a 59)
    output logic [11:0] color
);
// ---------------- layout ----------------
localparam int GRAPH_X0 = 64;
localparam int GRAPH_Y0 = 160;
localparam int GRAPH_W  = 512;
localparam int GRAPH_H  = 256;
localparam int GRAPH_X1 = GRAPH_X0 + GRAPH_W - 1;
localparam int GRAPH_Y1 = GRAPH_Y0 + GRAPH_H - 1;
localparam int SAMPLE_PIXELS = 4;
localparam int N_SAMPLES     = GRAPH_W / SAMPLE_PIXELS;   // 128 amostras

localparam bit DEMO = 1;   // 1 = anel começa com uma curva de demonstração; 0 = vazio (uso real)

// ---------------- cores ----------------
localparam logic [11:0] COLOR_BG     = 12'h001;
localparam logic [11:0] COLOR_GRAPH  = 12'h444;
localparam logic [11:0] COLOR_SETP   = 12'hFF0;
localparam logic [11:0] COLOR_MAX    = 12'hF00;
localparam logic [11:0] COLOR_MIN    = 12'h0CF;
localparam logic [11:0] COLOR_CURVE  = 12'hFFF;

logic in_graph;
logic [11:0] color_next;

assign in_graph = (GRAPH_X0 <= pixel_x && pixel_x <= GRAPH_X1 &&
                   GRAPH_Y0 <= pixel_y && pixel_y <= GRAPH_Y1);

// ---------------- linhas de set point e histerese ----------------
logic [9:0] y_max, y_min, y_setp;
temp_to_y #(.GRAPH_Y1 (GRAPH_Y1), .GRAPH_H (GRAPH_H)) max_to_y  (.temp(temp_max),  .y(y_max));
temp_to_y #(.GRAPH_Y1 (GRAPH_Y1), .GRAPH_H (GRAPH_H)) min_to_y  (.temp(temp_min),  .y(y_min));
temp_to_y #(.GRAPH_Y1 (GRAPH_Y1), .GRAPH_H (GRAPH_H)) setp_to_y (.temp(temp_setp), .y(y_setp));

// ---------------- anel de amostras e curva ----------------
// o anel avança 1 passo no último pixel de cada grupo de 4 colunas, dentro do gráfico
logic rotate;
assign rotate = pixel_tick && (pixel_x >= GRAPH_X0) && (pixel_x <= GRAPH_X1) &&
                (pixel_x[1:0] == 2'b11);

logic       s_valid;
logic [9:0] s_temp;
logic [$clog2(N_SAMPLES):0] n_medidas;   // número de medidas (para o texto, depois)

ring_buffer #(.DEPTH(N_SAMPLES), .TEMP_W(10), .DEMO_FILL(DEMO)) u_ring (
    .clock      (clock),
    .reset      (reset),
    .rotate     (rotate),
    .frame_tick (frame_tick),
    .new_valid  (temp_valid),
    .new_temp   (temp_atual),
    .out_valid  (s_valid),
    .out_temp   (s_temp),
    .count      (n_medidas)
);

logic in_curve;
curve_layer #(.GRAPH_X0(GRAPH_X0), .SAMPLE_PIXELS(SAMPLE_PIXELS), .THICK(2)) u_curve (
    .clock        (clock),
    .rotate       (rotate),
    .pixel_x      (pixel_x),
    .pixel_y      (pixel_y),
    .in_graph     (in_graph),
    .sample_valid (s_valid),
    .sample_temp  (s_temp),
    .in_curve     (in_curve)
);

// ---------------- texto (área acima do gráfico) ----------------
logic        in_text;
logic [11:0] text_color;

text_layer u_text (
    .clock      (clock),
    .pixel_x    (pixel_x),
    .pixel_y    (pixel_y),
    .temp_atual (temp_atual),
    .temp_setp  (temp_setp),
    .ext_min    (ext_min),
    .ext_max    (ext_max),
    .status     (status),
    .time_min   (time_min),
    .time_sec   (time_sec),
    .n_medidas  (n_medidas),
    .in_text    (in_text),
    .text_color (text_color)
);

// ---------------- mixer: a última atribuição vence ----------------
always_comb begin
    color_next = COLOR_BG;
    if (in_graph) begin
        color_next = COLOR_GRAPH;
        if (pixel_y == y_min  || pixel_y == y_min  + 1) color_next = COLOR_MIN;
        if (pixel_y == y_max  || pixel_y == y_max  + 1) color_next = COLOR_MAX;
        if (pixel_y == y_setp || pixel_y == y_setp + 1) color_next = COLOR_SETP;
        if (in_curve)                                   color_next = COLOR_CURVE;
    end
    if (in_text) color_next = text_color;   // o texto só existe acima do gráfico (y < 160)
end

always_ff @(posedge clock) begin
    if (pixel_tick) color <= color_next;   // 1 estágio de latência
end

endmodule