/*
    Configuracao do set point pelo teclado PS/2 (scan code set 2).

    Digitos 0-9 (fileira superior ou teclado numerico), ',' ou '.' para a casa
    decimal, ENTER confirma, BACKSPACE apaga, ESC cancela.
    Faixa aceita: 1,0 a 98,9 graus. Histerese fixa de +/-1,0 grau.
    Valores em decimos de grau.
*/
module hist_changer #(
    parameter logic [9:0] DEFAULT_SP = 10'd250,
    parameter logic [9:0] HYSTERESIS = 10'd10
)(
    input  logic        clock,
    input  logic        reset,
    input  logic [7:0]  ps2_code,
    input  logic        ps2_flag,       // troca de nivel a cada byte recebido
    output logic [9:0]  set_point,
    output logic [9:0]  limit_low,
    output logic [9:0]  limit_high,
    output logic        new_set_point,  // pulso
    output logic        entering,
    output logic [11:0] entry_digits    // para o display (E = apagado)
);
    // Sincronizacao do flag (dominio do PS/2 -> clock do sistema)
    logic [2:0] flag_sync;
    logic       new_byte;

    always_ff @(posedge clock or posedge reset) begin
        if (reset) flag_sync <= '0;
        else       flag_sync <= {flag_sync[1:0], ps2_flag};
    end

    assign new_byte = flag_sync[2] ^ flag_sync[1];

    // Decodificacao das teclas numericas
    logic       is_digit;
    logic [3:0] key;

    always_comb begin
        is_digit = 1'b1;
        case (ps2_code)
            8'h45, 8'h70: key = 4'd0;
            8'h16, 8'h69: key = 4'd1;
            8'h1E, 8'h72: key = 4'd2;
            8'h26, 8'h7A: key = 4'd3;
            8'h25, 8'h6B: key = 4'd4;
            8'h2E, 8'h73: key = 4'd5;
            8'h36, 8'h74: key = 4'd6;
            8'h3D, 8'h6C: key = 4'd7;
            8'h3E, 8'h75: key = 4'd8;
            8'h46, 8'h7D: key = 4'd9;
            default: begin key = 4'd0; is_digit = 1'b0; end
        endcase
    end

    // Valor em digitacao
    logic [3:0] tens, unit, dec;
    logic [1:0] n_int;
    logic       comma, has_dec;
    logic       released, extended;
    logic [9:0] typed_value;

    bcd_to_decimal u_entry_value (
        .digits  ({tens, unit, dec}),
        .decimal (typed_value)
    );

    always_ff @(posedge clock or posedge reset) begin
        if (reset) begin
            set_point     <= DEFAULT_SP;
            new_set_point <= 1'b0;
            {tens, unit, dec} <= '0;
            n_int    <= '0;
            comma    <= 1'b0;
            has_dec  <= 1'b0;
            released <= 1'b0;
            extended <= 1'b0;
        end else begin
            new_set_point <= 1'b0;

            if (new_byte) begin
                if (ps2_code == 8'hF0) begin
                    released <= 1'b1;
                end else if (ps2_code == 8'hE0) begin
                    extended <= 1'b1;
                end else begin
                    released <= 1'b0;
                    extended <= 1'b0;

                    // so trata a tecla pressionada; das estendidas, apenas o ENTER numerico
                    if (!released && (!extended || ps2_code == 8'h5A)) begin
                        if (is_digit) begin
                            if (!comma && n_int < 2'd2) begin
                                tens  <= unit;
                                unit  <= key;
                                n_int <= n_int + 2'd1;
                            end else if (comma && !has_dec) begin
                                dec     <= key;
                                has_dec <= 1'b1;
                            end
                        end else begin
                            case (ps2_code)
                                8'h41, 8'h49, 8'h71: if (n_int != 2'd0) comma <= 1'b1;

                                8'h66: begin                     // BACKSPACE
                                    if (has_dec) begin
                                        dec     <= '0;
                                        has_dec <= 1'b0;
                                    end else if (comma) begin
                                        comma <= 1'b0;
                                    end else if (n_int != 2'd0) begin
                                        unit  <= tens;
                                        tens  <= '0;
                                        n_int <= n_int - 2'd1;
                                    end
                                end

                                8'h5A, 8'h76: begin              // ENTER ou ESC
                                    if (ps2_code == 8'h5A && n_int != 2'd0 &&
                                        typed_value >= 10'd10 && typed_value <= 10'd989) begin
                                        set_point     <= typed_value;
                                        new_set_point <= 1'b1;
                                    end
                                    {tens, unit, dec} <= '0;
                                    n_int   <= '0;
                                    comma   <= 1'b0;
                                    has_dec <= 1'b0;
                                end

                                default: ;
                            endcase
                        end
                    end
                end
            end
        end
    end

    assign limit_low  = set_point - HYSTERESIS;
    assign limit_high = set_point + HYSTERESIS;

    assign entering     = (n_int != 2'd0);
    assign entry_digits = { (n_int == 2'd2) ? tens : 4'hE,
                            (n_int != 2'd0) ? unit : 4'hE,
                            has_dec         ? dec  : 4'hE };
endmodule
