// Camada de texto (área y < 160 da tela).
//
// A tela de texto é uma grade de células de 16x16 pixels: 40 colunas x 10 linhas.
// Cada caractere é um glifo 5x7 ampliado 2x. O layout está escrito como texto nas strings
// ROW1, ROW3, ROW5 e ROW7: cada string tem 40 caracteres (1 por coluna) e o '#' marca
// onde entram os dígitos dos dados. Linhas pares (0, 2, 4...) ficam em branco.
module text_layer (
    input  logic        clock,
    input  logic [9:0]  pixel_x, pixel_y,
    input  logic [9:0]  temp_atual, temp_setp, ext_min, ext_max,   // décimos de °C (até 99,9)
    input  logic [1:0]  status,                                    // 00 NORMAL, 01 ABAIXO, 10 ACIMA
    input  logic [6:0]  time_min,                                  // 0 a 99
    input  logic [5:0]  time_sec,                                  // 0 a 59
    input  logic [7:0]  n_medidas,                                 // 0 a 128
    output logic        in_text,                                   // este pixel é tinta?
    output logic [11:0] text_color
);

    // ---------------- layout (colunas 0 a 39) ----------------
    //                                     0         1         2         3
    //                                     0123456789012345678901234567890123456789
    localparam logic [319:0] ROW1 = " TEMP: ##.# C         SET: ##.# C       ";
    localparam logic [319:0] ROW3 = " MIN:  ##.# C         MAX: ##.# C       ";
    localparam logic [319:0] ROW5 = " STATUS: ######       TEMPO: ##:##      ";
    localparam logic [319:0] ROW7 = " AMOSTRAS: ###        ESCALA: 0.5S/TEMP ";   // <- a escala de tempo está aqui (coluna 30)

    // ---------------- dígitos dos dados ----------------
    // Calculados e guardados em registradores (os dados mudam devagar), para a divisão
    // não ficar no caminho do pixel.
    function automatic logic [11:0] tdig(input logic [9:0] v);      // {dezena, unidade, décimo}
        return {4'((v / 100) % 10), 4'((v / 10) % 10), 4'(v % 10)};
    endfunction

    logic [11:0] t_atual, t_setp, t_emin, t_emax;
    logic [3:0]  m1, m0, s1, s0, c2, c1, c0;

    always_ff @(posedge clock) begin
        t_atual <= tdig(temp_atual);
        t_setp  <= tdig(temp_setp);
        t_emin  <= tdig(ext_min);
        t_emax  <= tdig(ext_max);
        m1 <= 4'(time_min / 10);          m0 <= 4'(time_min % 10);
        s1 <= 4'(time_sec / 10);          s0 <= 4'(time_sec % 10);
        c2 <= 4'(n_medidas / 100);        c1 <= 4'((n_medidas / 10) % 10);   c0 <= 4'(n_medidas % 10);
    end

    // ---------------- posição do pixel ----------------
    logic [5:0] cc;         // coluna da célula (0 a 39)
    logic [3:0] cr;         // linha da célula (0 a 9)
    logic [2:0] gx, gy;     // posição dentro do glifo (cada ponto do glifo vale 2x2 pixels)
    assign cc = pixel_x[9:4];
    assign cr = pixel_y[7:4];
    assign gx = pixel_x[3:1];
    assign gy = pixel_y[3:1];

    // ---------------- qual caractere (código ASCII) vai nesta célula ----------------
    // Dígito em ASCII = {4'h3, dígito}  ('0' = 8'h30 ... '9' = 8'h39)
    logic [319:0] row;
    logic [47:0]  word;
    logic [7:0]   ch;

    always_comb begin
        case (cr)
            4'd1:    row = ROW1;
            4'd3:    row = ROW3;
            4'd5:    row = ROW5;
            4'd7:    row = ROW7;
            default: row = '0;
        endcase

        word = (status == 2'b01) ? "ABAIXO" : (status == 2'b10) ? "ACIMA " : "NORMAL";

        ch = (cc < 6'd40) ? row[8*(39 - cc) +: 8] : 8'h20;      // texto fixo da string

        case (cr)                                               // troca os '#' pelos dados
            4'd1: case (cc)
                6'd7:  ch = {4'h3, t_atual[11:8]};   6'd8:  ch = {4'h3, t_atual[7:4]};   6'd10: ch = {4'h3, t_atual[3:0]};
                6'd27: ch = {4'h3, t_setp[11:8]};    6'd28: ch = {4'h3, t_setp[7:4]};    6'd30: ch = {4'h3, t_setp[3:0]};
                default: ;
            endcase
            4'd3: case (cc)
                6'd7:  ch = {4'h3, t_emin[11:8]};    6'd8:  ch = {4'h3, t_emin[7:4]};    6'd10: ch = {4'h3, t_emin[3:0]};
                6'd27: ch = {4'h3, t_emax[11:8]};    6'd28: ch = {4'h3, t_emax[7:4]};    6'd30: ch = {4'h3, t_emax[3:0]};
                default: ;
            endcase
            4'd5: case (cc)
                6'd9, 6'd10, 6'd11, 6'd12, 6'd13, 6'd14: ch = word[8*(14 - cc) +: 8];
                6'd29: ch = {4'h3, m1};   6'd30: ch = {4'h3, m0};
                6'd32: ch = {4'h3, s1};   6'd33: ch = {4'h3, s0};
                default: ;
            endcase
            4'd7: case (cc)
                6'd11: ch = {4'h3, c2};   6'd12: ch = {4'h3, c1};   6'd13: ch = {4'h3, c0};
                default: ;
            endcase
            default: ;
        endcase
    end

    // ---------------- fonte 5x7: 7 linhas de 5 bits (linha de cima primeiro) ----------------
    function automatic logic [34:0] glyph(input logic [7:0] c);
        case (c)
            "0": return 35'b01110_10001_10011_10101_11001_10001_01110;
            "1": return 35'b00100_01100_00100_00100_00100_00100_01110;
            "2": return 35'b01110_10001_00001_00010_00100_01000_11111;
            "3": return 35'b11111_00010_00100_00010_00001_10001_01110;
            "4": return 35'b00010_00110_01010_10010_11111_00010_00010;
            "5": return 35'b11111_10000_11110_00001_00001_10001_01110;
            "6": return 35'b00110_01000_10000_11110_10001_10001_01110;
            "7": return 35'b11111_00001_00010_00100_01000_01000_01000;
            "8": return 35'b01110_10001_10001_01110_10001_10001_01110;
            "9": return 35'b01110_10001_10001_01111_00001_00010_01100;
            ".": return 35'b00000_00000_00000_00000_00000_01100_01100;
            ":": return 35'b00000_00100_00100_00000_00100_00100_00000;
            "/": return 35'b00001_00010_00010_00100_01000_01000_10000;
            "A": return 35'b01110_10001_10001_11111_10001_10001_10001;
            "B": return 35'b11110_10001_10001_11110_10001_10001_11110;
            "C": return 35'b01110_10001_10000_10000_10000_10001_01110;
            "E": return 35'b11111_10000_10000_11110_10000_10000_11111;
            "I": return 35'b01110_00100_00100_00100_00100_00100_01110;
            "L": return 35'b10000_10000_10000_10000_10000_10000_11111;
            "M": return 35'b10001_11011_10101_10101_10001_10001_10001;
            "N": return 35'b10001_11001_11001_10101_10011_10011_10001;
            "O": return 35'b01110_10001_10001_10001_10001_10001_01110;
            "P": return 35'b11110_10001_10001_11110_10000_10000_10000;
            "R": return 35'b11110_10001_10001_11110_10100_10010_10001;
            "S": return 35'b01111_10000_10000_01110_00001_00001_11110;
            "T": return 35'b11111_00100_00100_00100_00100_00100_00100;
            "U": return 35'b10001_10001_10001_10001_10001_10001_01110;
            "X": return 35'b10001_10001_01010_00100_01010_10001_10001;
            default: return 35'd0;      // espaço
        endcase
    endfunction

    // ---------------- este pixel é tinta? ----------------
    logic [34:0] g;
    logic [4:0]  r;                     // a linha do glifo que está sendo desenhada
    assign g = glyph(ch);

    always_comb begin
        case (gy)
            3'd0: r = g[34:30];   3'd1: r = g[29:25];   3'd2: r = g[24:20];   3'd3: r = g[19:15];
            3'd4: r = g[14:10];   3'd5: r = g[9:5];     3'd6: r = g[4:0];     default: r = 5'd0;
        endcase
    end

    // glifo ocupa as colunas gx = 1 a 5 da célula; gx = 1 é o bit mais à esquerda (r[4])
    assign in_text = (pixel_y < 10'd160) && (cc < 6'd40) && (gx >= 3'd1) && (gx <= 3'd5) && r[3'd5 - gx];

    // texto branco; a palavra de status muda de cor (verde, ciano, vermelho)
    assign text_color = (cr == 4'd5 && cc >= 6'd9 && cc <= 6'd14)
                        ? ((status == 2'b01) ? 12'h0CF : (status == 2'b10) ? 12'hF00 : 12'h0F0)
                        : 12'hFFF;

endmodule
