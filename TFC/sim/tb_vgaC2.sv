`timescale 1ns/1ps

// Monitor virtual: olha só para os pinos de saída do top (como um monitor real),
// captura 1 quadro inteiro, confere os tempos e grava a imagem em PPM.
module tb_vga;

    // Caminho do arquivo de saída. Use caminho absoluto se quiser escolher a pasta.
    localparam string OUT_FILE = "frame.ppm";

    localparam int H_TOTAL  = 800;
    localparam int V_TOTAL  = 525;
    localparam int H_ACTIVE = 640;
    localparam int V_ACTIVE = 480;
    localparam int V_VS_START = 490;                  // linha em que o VS cai
    localparam int FRAME_SAMPLES = H_TOTAL * V_TOTAL; // 420000 pixels por quadro

    // ---------- Valores que o vga_top liga nas entradas (mantenha iguais!) ----------
    localparam int TEMP_SETP = 250;   // décimos de °C
    localparam int TEMP_MAX  = 260;   // limite superior desenhado
    localparam int TEMP_MIN  = 240;   // limite inferior desenhado

    // ---------- Layout e cores do controlador_grafico (mantenha iguais!) ----------
    localparam int GRAPH_X0 = 64;
    localparam int GRAPH_Y0 = 160;
    localparam int GRAPH_W  = 512;
    localparam int GRAPH_H  = 256;
    localparam int GRAPH_X1 = GRAPH_X0 + GRAPH_W - 1;
    localparam int GRAPH_Y1 = GRAPH_Y0 + GRAPH_H - 1;
    localparam int LINE_THICK = 2;                    // espessura das linhas em pixels

    localparam logic [11:0] COLOR_BG    = 12'h001;
    localparam logic [11:0] COLOR_GRAPH = 12'h444;
    localparam logic [11:0] COLOR_SETP  = 12'hFF0;
    localparam logic [11:0] COLOR_MAX   = 12'hF00;
    localparam logic [11:0] COLOR_MIN   = 12'h0CF;
    localparam logic [11:0] COLOR_CURVE = 12'hFFF;

    // ---------- Curva de demonstração (mesma do ring_buffer com DEMO_FILL = 1) ----------
    localparam bit DEMO_CURVE    = 1;
    localparam int N_SAMPLES     = GRAPH_W / 4;          // 128 colunas de 4 pixels
    function automatic int demo_temp(input int k);        // temperatura da coluna k
        if (k < N_SAMPLES/2) return 200 + 4 * k;
        return 200 + 4 * (N_SAMPLES - 1 - k);
    endfunction

    // ---------------- DUT ----------------
    logic       clock = 1'b0;
    logic       cpu_resetn = 1'b0;
    logic [3:0] color_red, color_green, color_blue;
    logic       vga_hs, vga_vs;

    vga_top dut (
        .clock      (clock),
        .cpu_resetn (cpu_resetn),
        .color_red  (color_red),
        .color_green(color_green),
        .color_blue (color_blue),
        .vga_hs     (vga_hs),
        .vga_vs     (vga_vs)
    );

    always #5 clock = ~clock;                         // 100 MHz

    initial begin
        #100;
        cpu_resetn = 1'b1;                            // solta o reset
    end

    // Proteção: se algo travar, encerra em vez de rodar para sempre
    initial begin
        #(60_000_000);                                // 60 ms
        $display("ERRO: timeout, nenhum quadro completo capturado.");
        $finish;
    end

    // ---------------- Monitor ----------------
    logic [11:0] frame [0:FRAME_SAMPLES-1];

    logic hs_prev = 1'b1, vs_prev = 1'b1;
    logic capturing = 1'b0, done = 1'b0;
    int   n = 0;                  // amostras já gravadas no quadro
    int   hs_low = 0, vs_low = 0; // largura (em pixels) do pulso atual
    int   since_vs = -1;          // pixels desde a última descida do VS
    int   erros = 0;

    // O monitor amostra 1 vez por pixel. Amostrar no negedge do clock, no ciclo
    // em que pix_tick = 1, pega as saídas no meio da janela estável.
    always @(negedge clock) begin
        if (dut.pixel_tick === 1'b1 && !done) begin

            // --- descida do VS: início do quadro (x = 0, y = 490) ---
            if (vs_prev === 1'b1 && vga_vs === 1'b0) begin
                if (since_vs >= 0 && since_vs != FRAME_SAMPLES) begin
                    erros++;
                    $display("ERRO: periodo do quadro = %0d pixels (esperado %0d)",
                             since_vs, FRAME_SAMPLES);
                end
                since_vs = 0;
                if (!capturing) begin
                    capturing = 1'b1;
                    n = 0;
                end
            end

            // --- medida da largura do HS (esperado 96 pixels) ---
            if (vga_hs === 1'b0) hs_low++;
            else if (hs_prev === 1'b0) begin
                if (hs_low != 96) begin
                    erros++;
                    if (erros < 10) $display("ERRO: HS com %0d pixels (esperado 96)", hs_low);
                end
                hs_low = 0;
            end

            // --- medida da largura do VS (esperado 2 linhas = 1600 pixels) ---
            if (vga_vs === 1'b0) vs_low++;
            else if (vs_prev === 1'b0) begin
                if (vs_low != 2 * H_TOTAL) begin
                    erros++;
                    $display("ERRO: VS com %0d pixels (esperado %0d)", vs_low, 2 * H_TOTAL);
                end
                vs_low = 0;
            end

            // --- captura do quadro ---
            if (capturing) begin
                frame[n] = {color_red, color_green, color_blue};
                n++;
                if (n == FRAME_SAMPLES) begin
                    capturing = 1'b0;
                    done = 1'b1;
                end
            end

            if (since_vs >= 0) since_vs++;
            hs_prev = vga_hs;
            vs_prev = vga_vs;
        end
    end


    // ---------------- Medidas no quadro capturado ----------------
    // y esperado de uma linha: mesma conta do temp_to_y (0,2 °C por pixel, travado no topo)
    function automatic int y_esperado(input int temp_c10);
        int off;
        off = temp_c10 / 2;
        if (off > GRAPH_H - 1) return GRAPH_Y0;
        return GRAPH_Y1 - off;
    endfunction

    // Cor do pixel visivel (x, y) dentro do quadro capturado
    function automatic logic [11:0] pix(input int x, input int y);
        return frame[(y + (V_TOTAL - V_VS_START)) * H_TOTAL + x];
    endfunction

    // Linha horizontal: a faixa esperada tem que estar toda na cor da linha (ou coberta pela curva,
    // que tem prioridade) e a cor da linha nao pode aparecer em nenhum outro lugar da tela.
    task automatic checar_linha(input string nome, input logic [11:0] cor, input int temp_c10);
        int ye, fora, falta, coberta;
        logic [11:0] c;
        bit na_faixa;
        ye = y_esperado(temp_c10);
        fora = 0; falta = 0; coberta = 0;
        for (int yy = 0; yy < V_ACTIVE; yy++)
            for (int xx = 0; xx < H_ACTIVE; xx++) begin
                c = pix(xx, yy);
                na_faixa = (xx >= GRAPH_X0 && xx <= GRAPH_X1 && yy >= ye && yy < ye + LINE_THICK);
                if (na_faixa) begin
                    if (c === COLOR_CURVE) coberta++;
                    else if (c !== cor)    falta++;
                end else if (c === cor && yy >= GRAPH_Y0) fora++;   // y < 160 e a area de texto
            end
        if (fora == 0 && falta == 0)
            $display("OK    %-12s: y=%0d..%0d  x=%0d..%0d  (%0d pixels cobertos pela curva)",
                     nome, ye, ye + LINE_THICK - 1, GRAPH_X0, GRAPH_X1, coberta);
        else begin
            erros++;
            $display("ERRO  %-12s: y esperado %0d..%0d  pixels fora da faixa=%0d  faltando na faixa=%0d",
                     nome, ye, ye + LINE_THICK - 1, fora, falta);
        end
    endtask

    // Fundo: fora do retangulo so a cor de fundo; dentro, so cinza, linhas ou curva.
    task automatic checar_fundo();
        int erro_fora, erro_dentro;
        logic [11:0] c;
        bit dentro;
        erro_fora = 0; erro_dentro = 0;
        for (int yy = 0; yy < V_ACTIVE; yy++)
            for (int xx = 0; xx < H_ACTIVE; xx++) begin
                c = pix(xx, yy);
                dentro = (xx >= GRAPH_X0 && xx <= GRAPH_X1 && yy >= GRAPH_Y0 && yy <= GRAPH_Y1);
                if (!dentro) begin
                    if (c !== COLOR_BG && yy >= GRAPH_Y0) erro_fora++;   // y < 160 e a area de texto
                end else if (c !== COLOR_GRAPH && c !== COLOR_SETP && c !== COLOR_MAX &&
                             c !== COLOR_MIN   && c !== COLOR_CURVE) erro_dentro++;
            end
        if (erro_fora == 0 && erro_dentro == 0)
            $display("OK    area grafico: x=%0d..%0d y=%0d..%0d, fora so fundo", GRAPH_X0, GRAPH_X1, GRAPH_Y0, GRAPH_Y1);
        else begin
            erros++;
            $display("ERRO  area grafico: %0d pixels errados fora, %0d dentro", erro_fora, erro_dentro);
        end
    endtask

    // Curva: confere cada uma das 128 colunas contra a onda de demonstracao.
    //  - o trecho horizontal (os 4 pixels do grupo) tem que estar na altura da amostra
    //  - no 1o pixel do grupo, o traco vertical liga a amostra anterior a atual
    //  - nenhum pixel da cor da curva fora da area do grafico
    task automatic checar_curva();
        int yk, yp, lo, hi, falhas_h, falhas_v, fora, total;
        logic [11:0] c;
        falhas_h = 0; falhas_v = 0; fora = 0; total = 0;
        for (int k = 0; k < N_SAMPLES; k++) begin
            yk = y_esperado(demo_temp(k));
            for (int j = 0; j < 4; j++)                 // os 4 pixels de largura da coluna
                for (int t = 0; t < LINE_THICK; t++)
                    if (pix(GRAPH_X0 + 4*k + j, yk + t) !== COLOR_CURVE) begin
                        falhas_h++;
                        if (falhas_h < 5) $display("ERRO  curva coluna %0d: falta pixel em x=%0d y=%0d", k, GRAPH_X0 + 4*k + j, yk + t);
                    end
            if (k > 0) begin
                yp = y_esperado(demo_temp(k-1));
                lo = (yp < yk) ? yp : yk;
                hi = (yp < yk) ? yk : yp;
                for (int yy = lo; yy <= hi + LINE_THICK - 1; yy++)
                    if (pix(GRAPH_X0 + 4*k, yy) !== COLOR_CURVE) begin
                        falhas_v++;
                        if (falhas_v < 5) $display("ERRO  curva coluna %0d: falta traco vertical em y=%0d", k, yy);
                    end
            end
        end
        for (int yy = 0; yy < V_ACTIVE; yy++)
            for (int xx = 0; xx < H_ACTIVE; xx++) begin
                c = pix(xx, yy);
                if (c === COLOR_CURVE && yy >= GRAPH_Y0) begin   // y < 160 e a area de texto
                    total++;
                    if (xx < GRAPH_X0 || xx > GRAPH_X1 || yy < GRAPH_Y0 || yy > GRAPH_Y1) fora++;
                end
            end
        if (falhas_h == 0 && falhas_v == 0 && fora == 0)
            $display("OK    curva       : %0d colunas conferidas, %0d pixels", N_SAMPLES, total);
        else begin
            erros++;
            $display("ERRO  curva       : horizontal=%0d vertical=%0d fora do grafico=%0d", falhas_h, falhas_v, fora);
        end
    endtask

    // ---------------- Fim: confere e grava a imagem ----------------
    initial begin
        int fd, idx, x, y, row;
        logic [11:0] c;

        wait (done);
        #20;

        // 1) o blanking tem que ser preto
        for (idx = 0; idx < FRAME_SAMPLES; idx++) begin
            x   = idx % H_TOTAL;
            row = idx / H_TOTAL;
            y   = (row + V_VS_START) % V_TOTAL;
            if ((x >= H_ACTIVE || y >= V_ACTIVE) && frame[idx] !== 12'h000) begin
                erros++;
                if (erros < 10)
                    $display("ERRO: cor %h fora da area ativa (x=%0d y=%0d)", frame[idx], x, y);
            end
        end

        // 1b) medidas dos elementos graficos (posicao, extensao e quantidade de pixels)
        $display("---- medidas dos elementos graficos ----");
        checar_linha("limite alto", COLOR_MAX,  TEMP_MAX);
        checar_linha("set point",   COLOR_SETP, TEMP_SETP);
        checar_linha("limite baixo",COLOR_MIN,  TEMP_MIN);
        checar_fundo();
        if (DEMO_CURVE) checar_curva();
        $display("----------------------------------------");

        // 2) grava a area visivel 640x480 em PPM (P3, texto, valores 0..255)
        fd = $fopen(OUT_FILE, "w");
        $fwrite(fd, "P3\n%0d %0d\n255\n", H_ACTIVE, V_ACTIVE);
        for (y = 0; y < V_ACTIVE; y++) begin
            for (x = 0; x < H_ACTIVE; x++) begin
                c = frame[(y + (V_TOTAL - V_VS_START)) * H_TOTAL + x];
                $fwrite(fd, "%0d %0d %0d\n", c[11:8] * 17, c[7:4] * 17, c[3:0] * 17);
            end
        end
        $fclose(fd);

        if (erros == 0) $display("OK: timing correto, imagem gravada em %s", OUT_FILE);
        else            $display("FIM com %0d erro(s). Imagem gravada em %s", erros, OUT_FILE);
        $finish;
    end

endmodule
