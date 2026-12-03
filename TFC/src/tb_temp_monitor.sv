`timescale 1ns/1ps
// Testbench autoverificavel do sistema de monitoramento (requisitos do TF, exceto VGA).
// Tempos reduzidos por parametros: 1 "segundo" do sistema = 100_000 ciclos = 1 ms simulado.
module tb_temp_monitor;
    localparam int CLK_HZ = 100_000, BAUD = 10_000;     // 10 ciclos por bit
    localparam int BIT_NS = 100;

    logic clock = 0, reset = 1;
    logic ps2_clk = 1, ps2_data = 1;
    wire  sda;
    logic scl, txd;
    logic [7:0] display, display_en;

    always #5 clock = ~clock;
    pullup (sda);

    temp_monitor #(
        .CLK_HZ(CLK_HZ), .BAUD(BAUD),
        .I2C_CLK_DIV(4), .I2C_WAIT_TICKS(100), .DISPLAY_DIV(10)
    ) dut (
        .clock(clock), .reset(reset), .ps2_clk(ps2_clk), .ps2_data(ps2_data),
        .i2c_sda(sda), .i2c_scl(scl), .display(display),
        .display_en(display_en), .uart_txd(txd)
    );

    // ================= placar =================
    int checks = 0, errors = 0;

    task automatic fail(input string msg);
        errors++;
        $display("[%0t ns] FALHA: %s", $time, msg);
    endtask

    task automatic check(input string name, input logic [31:0] got, input logic [31:0] exp);
        checks++;
        if (got !== exp) fail($sformatf("%s: obtido %0d, esperado %0d", name, got, exp));
    endtask

    task automatic section(input string name);
        $display("---- %s", name);
    endtask

    // ================= modelo do ADT7420 =================
    logic        slave_low = 0;
    logic [15:0] sensor_raw = 16'h0C80;             // 25,0 C
    logic [15:0] shift_out;
    logic [7:0]  rx;
    bit          present = 1, online = 1, active = 0, reading = 0;
    int          bitn = 0, byten = 0, transactions = 0;
    assign sda = slave_low ? 1'b0 : 1'bz;

    always @(posedge reset) begin active = 0; slave_low = 0; end

    always @(negedge sda) if (scl === 1'b1 && !reset) begin        // START
        active = 1; bitn = -1; byten = 0; reading = 0; slave_low = 0;
        online = present;                        // so muda entre transacoes
    end
    always @(posedge sda) if (scl === 1'b1) active = 0;            // STOP

    always @(posedge scl) if (active && online) begin
        if (bitn >= 0 && bitn < 8) rx = {rx[6:0], sda !== 1'b0};
        if (bitn == 8 && reading && byten == 1) check("I2C: ACK do mestre apos MSB", sda !== 1'b0, 0);
        if (bitn == 8 && reading && byten == 2) check("I2C: NACK do mestre apos LSB", sda !== 1'b0, 1);
    end

    always @(negedge scl) if (active && online) begin
        bitn = bitn + 1;
        if (bitn == 9) begin bitn = 0; byten = byten + 1; end
        if (bitn == 8) begin
            if (byten == 0) begin
                checks++;
                if (rx[7:1] !== 7'h4B) fail($sformatf("I2C: endereco %h", rx[7:1]));
                slave_low = 1;
                if (rx[0]) begin reading = 1; shift_out = sensor_raw; transactions++; end
            end else if (!reading) begin
                check("I2C: registrador lido", rx, 0);
                slave_low = 1;
            end else slave_low = 0;                  // ACK/NACK vem do mestre
        end else if (reading && byten >= 1 && byten <= 2) begin
            slave_low = ~shift_out[15];
            shift_out = {shift_out[14:0], 1'b0};
        end else slave_low = 0;
    end

    // m = temperatura em 1/16 de grau (formato de 13 bits do sensor)
    function automatic logic [15:0] raw(input int m);
        logic [12:0] v;
        v = m[12:0];
        return {v, 3'b000};
    endfunction

    // valor esperado em decimos, calculado em ponto flutuante
    function automatic int expected_tenths(input int m);
        int t;
        if (m < 0) return 0;
        t = $rtoi($floor(m * 10.0 / 16.0 + 0.5));
        return (t > 999) ? 999 : t;
    endfunction

    task automatic settle();
        #600_000;                                    // varias leituras + UART
    endtask

    task automatic set_temp(input int m);
        sensor_raw = raw(m);
        settle();
        check($sformatf("temperatura (m=%0d)", m), dut.temperature, expected_tenths(m));
    endtask

    // ================= modelo do teclado PS/2 =================
    task automatic ps2_bit(input logic b);
        ps2_data = b; #500; ps2_clk = 0; #500; ps2_clk = 1;
    endtask

    task automatic ps2_byte(input logic [7:0] c);
        ps2_bit(0);
        for (int i = 0; i < 8; i++) ps2_bit(c[i]);
        ps2_bit(~^c);
        ps2_bit(1);
        #2000;
    endtask

    task automatic key(input logic [7:0] c);          // aperta e solta
        ps2_byte(c); ps2_byte(8'hF0); ps2_byte(c);
    endtask

    task automatic ext_key(input logic [7:0] c);      // tecla estendida
        ps2_byte(8'hE0); ps2_byte(c);
        ps2_byte(8'hE0); ps2_byte(8'hF0); ps2_byte(c);
    endtask

    // digitos, ',' , E = enter, X = esc, B = backspace
    task automatic type_keys(input string s);
        for (int i = 0; i < s.len(); i++) begin
            case (s[i])
                "0": key(8'h45);  "1": key(8'h16);  "2": key(8'h1E);  "3": key(8'h26);
                "4": key(8'h25);  "5": key(8'h2E);  "6": key(8'h36);  "7": key(8'h3D);
                "8": key(8'h3E);  "9": key(8'h46);  ",": key(8'h41);  "E": key(8'h5A);
                "X": key(8'h76);  "B": key(8'h66);
                default: fail("tecla desconhecida no testbench");
            endcase
        end
    endtask

    // ================= tempo de referencia =================
    int  seconds = 0;
    time last_tick = 0;

    always @(posedge reset) begin seconds = 0; last_tick = 0; end

    function automatic logic [23:0] to_bcd(input int s);
        int h, m, x;
        h = s / 3600; m = (s / 60) % 60; x = s % 60;
        return {4'(h/10), 4'(h%10), 4'(m/10), 4'(m%10), 4'(x/10), 4'(x%10)};
    endfunction

    always @(posedge dut.tick_1s) if (!reset) begin
        if (last_tick != 0) check("periodo do segundo (ns)", int'($time - last_tick), 1_000_000);
        last_tick = $time;
        seconds++;
        #1 check("relogio HHMMSS", dut.time_bcd, to_bcd(seconds));
    end

    // ================= receptor UART =================
    string line = "";
    string log_q[$];
    logic [7:0] ch;

    function automatic int digit_at(input string s, input int i);
        return int'(s[i]) - 48;
    endfunction

    task automatic end_of_line();
        int ts, n;
        $display("UART: %s", line);
        n = line.len();
        checks++;
        if (n < 12 || line[0] != "[" || line[3] != ":" || line[6] != ":" || line[9] != "]" || line[10] != " ") begin
            fail({"formato de log invalido: ", line});
        end else begin
            ts = (digit_at(line,1)*10 + digit_at(line,2)) * 3600
               + (digit_at(line,4)*10 + digit_at(line,5)) * 60
               + (digit_at(line,7)*10 + digit_at(line,8));
            checks++;
            if (ts > seconds || ts + 1 < seconds)
                fail($sformatf("instante do log %0d s, relogio %0d s", ts, seconds));
            log_q.push_back(line.substr(11, n-1));
        end
        line = "";
    endtask

    initial forever begin
        @(negedge txd);
        if (!reset) begin
            #(BIT_NS/2);
            check("UART: start bit", txd, 0);
            for (int i = 0; i < 8; i++) begin #(BIT_NS); ch[i] = txd; end
            #(BIT_NS);
            check("UART: stop bit", txd, 1);
            if      (ch == 8'h0A) end_of_line();
            else if (ch != 8'h0D) line = $sformatf("%s%c", line, ch);
        end
    end

    // proxima mensagem (sem o instante) deve ser exatamente esta
    task automatic check_log(input string exp);
        string got;
        checks++;
        if (log_q.size() == 0) fail({"log ausente: ", exp});
        else begin
            got = log_q.pop_front();
            if (got != exp) fail({"log esperado '", exp, "', recebido '", got, "'"});
        end
    endtask

    task automatic no_more_logs();
        checks++;
        while (log_q.size() != 0) fail({"log inesperado: ", log_q.pop_front()});
    endtask

    // ================= leitura dos displays =================
    function automatic string seg_char(input logic [6:0] s);
        case (s)
            7'b1000000: return "0";  7'b1111001: return "1";  7'b0100100: return "2";
            7'b0110000: return "3";  7'b0011001: return "4";  7'b0010010: return "5";
            7'b0000010: return "6";  7'b1111000: return "7";  7'b0000000: return "8";
            7'b0010000: return "9";
            7'b1111110: return "^";  7'b0111111: return "-";  7'b1110111: return "_";
            7'b1111111: return " ";
            default:    return "?";
        endcase
    endfunction

    // do display 7 (esquerda) ao 0 (direita); '.' depois do digito com ponto aceso
    task automatic check_display(input string exp);
        string s;
        int guard;
        s = "";
        for (int i = 7; i >= 0; i--) begin
            guard = 0;
            @(negedge clock);
            while (display_en !== ~(8'h01 << i) && guard < 2000) begin
                @(negedge clock);
                guard++;
            end
            if (guard >= 2000) fail($sformatf("display %0d nunca habilitado", i));
            s = {s, seg_char(display[6:0])};
            if (display[7] === 1'b0) s = {s, "."};
        end
        checks++;
        if (s != exp) fail({"display esperado '", exp, "', obtido '", s, "'"});
    endtask

    always @(negedge clock) if (!reset && $time > 10_000) begin
        if ($countones(~display_en) != 1) fail("mais de um (ou nenhum) anodo ativo");
    end

    // ================= verificacoes compostas =================
    task automatic check_setpoint(input int sp, input int st);
        check("set point", dut.set_point, sp);
        check("limite inferior", dut.limit_low, sp - 10);
        check("limite superior", dut.limit_high, sp + 10);
        check("status", dut.status, st);
    endtask

    task automatic check_startup();
        check_setpoint(250, 2);
        check("temperatura", dut.temperature, 250);
        check("minima", dut.min_temp, 250);
        check("maxima", dut.max_temp, 250);
        check_log("Temperatura dentro da faixa: 25,0C");
        check_log("Nova temperatura maxima 25,0C");
        check_log("Nova temperatura minima 25,0C");
        no_more_logs();
    endtask

    // ================= teste isolado: conversao (todos os 8192 codigos) =================
    logic        c_reset = 1;
    logic [15:0] c_raw = 0;
    logic [11:0] c_bcd;
    logic [9:0]  c_dec;

    conversor_temperatura u_conv (.clock(clock), .reset(c_reset), .msb(c_raw[15:8]),
                                  .lsb(c_raw[7:0]), .digits_bcd(c_bcd));
    bcd_to_decimal u_dec (.digits(c_bcd), .decimal(c_dec));

    bit conv_done = 0;
    initial begin
        int bad;
        bad = 0;
        repeat (3) @(negedge clock);
        c_reset = 0;
        for (int m = -4096; m < 4096; m++) begin
            c_raw = raw(m);
            repeat (6) @(negedge clock);
            checks++;
            if (c_dec !== expected_tenths(m)) begin
                bad++;
                if (bad <= 5) fail($sformatf("conversao m=%0d: %0d, esperado %0d", m, c_dec, expected_tenths(m)));
            end
        end
        if (bad > 5) fail($sformatf("conversao: %0d codigos errados", bad));
        conv_done = 1;
    end

    // ================= teste isolado: relogio ate virar as horas =================
    logic        t_reset = 1, t_tick;
    logic [23:0] t_bcd;
    elapsed_time #(.CLK_HZ(2)) u_clk_test (.clock(clock), .reset(t_reset), .tick_1s(t_tick), .time_bcd(t_bcd));

    bit time_done = 0;
    initial begin
        int bad;
        bad = 0;
        repeat (3) @(negedge clock);
        t_reset = 0;
        for (int s = 1; s <= 11000; s++) begin
            @(posedge t_tick);
            @(negedge clock);
            checks++;
            if (t_bcd !== to_bcd(s)) bad++;
        end
        if (bad != 0) fail($sformatf("relogio ate horas: %0d erros", bad));
        time_done = 1;
    end

    // ================= roteiro principal =================
    initial begin
        int trans_before, exp_t;

        section("1. Reset");
        #200 reset = 0;
        #100;
        check_setpoint(250, 0);
        check("tempo zerado", dut.time_bcd, 0);
        check("historico vazio", dut.history_count, 0);

        section("2. Primeira leitura do sensor");
        settle();
        check_startup();
        check_display("----25.0 ");

        section("3. Limites da histerese e extremos");
        set_temp(416);                                   // 26,0 (limite: ainda normal)
        check("status", dut.status, 2);
        check_log("Nova temperatura maxima 26,0C");
        no_more_logs();

        set_temp(418);                                   // 26,1
        check("status", dut.status, 3);
        check_log("Temperatura acima da faixa: 26,1C");
        check_log("Nova temperatura maxima 26,1C");
        no_more_logs();
        check_display("^^^^26.1 ");

        set_temp(384);                                   // 24,0 (limite)
        check("status", dut.status, 2);
        check_log("Temperatura dentro da faixa: 24,0C");
        check_log("Nova temperatura minima 24,0C");
        no_more_logs();

        set_temp(382);                                   // 23,9
        check("status", dut.status, 1);
        check_log("Temperatura abaixo da faixa: 23,9C");
        check_log("Nova temperatura minima 23,9C");
        no_more_logs();
        check_display("____23.9 ");

        set_temp(400);
        check_log("Temperatura dentro da faixa: 25,0C");
        no_more_logs();
        trans_before = transactions;
        settle();                                        // mesma leitura: nenhum log
        check("leituras continuas", transactions > trans_before + 5, 1);
        no_more_logs();
        check("minima mantida", dut.min_temp, 239);
        check("maxima mantida", dut.max_temp, 261);

        section("4. Teclado: configuracao do set point");
        type_keys("2");
        #20_000; check_display("  2. 25.0 ");
        type_keys("7");
        #20_000; check_display(" 27. 25.0 ");
        check("set point so muda no ENTER", dut.set_point, 250);
        type_keys("E"); settle();
        check_setpoint(270, 1);
        check_log("Novo set point (+/-1C): 27,0C");
        check_log("Temperatura abaixo da faixa: 25,0C");
        no_more_logs();
        check_display("____25.0 ");

        type_keys("22,5");
        #20_000; check_display(" 22.525.0 ");
        type_keys("E"); settle();
        check_setpoint(225, 3);
        check_log("Novo set point (+/-1C): 22,5C");
        check_log("Temperatura acima da faixa: 25,0C");
        no_more_logs();

        type_keys("39B0E"); settle();                    // backspace -> 30
        check_setpoint(300, 1);
        check_log("Novo set point (+/-1C): 30,0C");
        check_log("Temperatura abaixo da faixa: 25,0C");
        no_more_logs();

        type_keys("251E"); settle();                     // 3o digito ignorado
        check_setpoint(250, 2);
        check_log("Novo set point (+/-1C): 25,0C");
        check_log("Temperatura dentro da faixa: 25,0C");
        no_more_logs();

        key(8'h72); key(8'h74); key(8'h71); key(8'h73);  // teclado numerico: 26.5
        ext_key(8'h5A); settle();                        // ENTER numerico
        check_setpoint(265, 1);
        check_log("Novo set point (+/-1C): 26,5C");
        check_log("Temperatura abaixo da faixa: 25,0C");
        no_more_logs();

        type_keys("26,5E"); settle();                    // repetido: so o log do set point
        check_log("Novo set point (+/-1C): 26,5C");
        no_more_logs();

        section("5. Teclado: entradas canceladas ou invalidas");
        type_keys("40X"); type_keys("E");                // ESC
        type_keys("0E");                                 // abaixo da faixa aceita
        type_keys("99E");                                // acima da faixa aceita
        type_keys("5BE");                                // apagou tudo
        settle();
        check_setpoint(265, 1);
        no_more_logs();

        type_keys("2"); ext_key(8'h75); type_keys("4E"); settle();   // seta ignorada
        check_setpoint(240, 2);
        check_log("Novo set point (+/-1C): 24,0C");
        check_log("Temperatura dentro da faixa: 25,0C");
        no_more_logs();

        type_keys("1E"); settle();                       // menor valor
        check_setpoint(10, 3);
        check_log("Novo set point (+/-1C): 1,0C");
        check_log("Temperatura acima da faixa: 25,0C");
        no_more_logs();

        type_keys(",98,9E"); settle();                   // virgula inicial ignorada; maior valor
        check_setpoint(989, 1);
        check_log("Novo set point (+/-1C): 98,9C");
        check_log("Temperatura abaixo da faixa: 25,0C");
        no_more_logs();

        type_keys("25,07E"); settle();                   // 2a casa decimal ignorada
        check_setpoint(250, 2);
        check_log("Novo set point (+/-1C): 25,0C");
        check_log("Temperatura dentro da faixa: 25,0C");
        no_more_logs();

        section("6. Faixa do sensor");
        set_temp(0);
        check_log("Temperatura abaixo da faixa: 0,0C");
        check_log("Nova temperatura minima 0,0C");
        no_more_logs();
        set_temp(-80);                                   // negativa aparece como 0,0
        set_temp(1);                                     // 0,1
        set_temp(80);                                    // 5,0
        no_more_logs();
        check_display("____05.0 ");
        set_temp(1600);                                  // 100 C satura em 99,9
        check_log("Temperatura acima da faixa: 99,9C");
        check_log("Nova temperatura maxima 99,9C");
        no_more_logs();
        set_temp(2400);
        no_more_logs();
        set_temp(400);
        check_log("Temperatura dentro da faixa: 25,0C");
        no_more_logs();

        section("7. Sensor sem resposta (NACK)");
        present = 0;
        #50_000;
        sensor_raw = raw(480);
        settle();
        check("temperatura mantida sem ACK", dut.temperature, 250);
        no_more_logs();
        present = 1;
        settle();
        check("temperatura apos reconectar", dut.temperature, 300);
        check_log("Temperatura acima da faixa: 30,0C");
        no_more_logs();
        set_temp(400);
        check_log("Temperatura dentro da faixa: 25,0C");
        no_more_logs();

        section("8. Historico FIFO (120 pontos, 100 guardados)");
        @(posedge dut.tick_1s);
        repeat (3) @(negedge clock);
        for (int k = 0; k < 120; k++) begin              // um valor diferente por segundo
            sensor_raw = raw(320 + 2*k);
            @(posedge dut.tick_1s);
            repeat (3) @(negedge clock);
            check($sformatf("ponto novo %0d", k), dut.history[9:0], expected_tenths(320 + 2*k));
        end
        check("quantidade de pontos", dut.history_count, 100);
        for (int i = 0; i < 100; i++) begin
            exp_t = expected_tenths(320 + 2*(119 - i));
            check($sformatf("historico[%0d]", i), dut.history[10*i +: 10], exp_t);
        end
        check("relogio passou de 1 minuto", dut.time_bcd[15:8] != 0, 1);
        #600_000;
        log_q.delete();                                  // logs da rampa (formato ja conferido)

        section("9. Reset durante a operacao");
        type_keys("30E"); settle();
        check("set point antes do reset", dut.set_point, 300);
        log_q.delete();
        type_keys("4");                                  // digitacao pela metade
        present = 0;
        reset = 1; #200;
        sensor_raw = raw(400);
        reset = 0; #20_000;
        check_setpoint(250, 0);
        check("tempo zerado", dut.time_bcd, 0);
        check("historico zerado", dut.history_count, 0);
        check("minima zerada", dut.min_temp, 0);
        check("maxima zerada", dut.max_temp, 0);
        check_display("    00.0 ");                      // sem leitura e sem digitacao
        no_more_logs();
        present = 1;
        settle();
        check_startup();

        wait (conv_done && time_done);
        $display("==============================================");
        $display("%0d verificacoes, %0d falha(s)", checks, errors);
        if (errors == 0) $display("RESULTADO: PASSOU");
        else             $display("RESULTADO: FALHOU");
        $finish;
    end

    initial begin
        #600_000_000;
        $display("RESULTADO: FALHOU (tempo esgotado, simulacao travada)");
        $finish;
    end
endmodule
