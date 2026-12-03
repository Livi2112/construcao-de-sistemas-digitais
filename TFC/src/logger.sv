// Monta e transmite uma linha de log:  [HH:MM:SS] <mensagem>XX,XC\r\n
module logger #(
    parameter int CLKS_PER_BIT = 868
)(
    input  logic        clk,
    input  logic        reset,
    input  logic [9:0]  value,        // temperatura em decimos de grau
    input  logic [23:0] time_bcd,     // HHMMSS em BCD
    input  logic        update,       // pulso: registrar novo evento
    input  logic [2:0]  log_type,
    output logic        busy,
    output logic        tx
);

    localparam logic [2:0] MAX_TEMP = 3'd0,
                           MIN_TEMP = 3'd1,
                           NEW_SP   = 3'd2,
                           OVER     = 3'd3,
                           UNDER    = 3'd4,
                           OK       = 3'd5;

    localparam logic [8*24-1:0] STR_MAX  = "Nova temperatura maxima ";
    localparam logic [8*24-1:0] STR_MIN  = "Nova temperatura minima ";
    localparam logic [8*24-1:0] STR_SP   = "Novo set point (+/-1C): ";
    localparam logic [8*28-1:0] STR_OVER = "Temperatura acima da faixa: ";
    localparam logic [8*29-1:0] STR_UNDR = "Temperatura abaixo da faixa: ";
    localparam logic [8*29-1:0] STR_OK   = "Temperatura dentro da faixa: ";

    localparam logic [5:0] TLEN = 6'd11;     // tamanho de "[HH:MM:SS] "

    logic [9:0]  value_r;
    logic [23:0] time_r;
    logic [2:0]  type_r;

    logic [3:0] d_tens, d_unit, d_dec;
    always_comb begin
        d_tens = 4'(value_r / 10'd100);
        d_unit = 4'((value_r / 10'd10) % 10'd10);
        d_dec  = 4'(value_r % 10'd10);
    end

    logic [5:0] cnt;
    logic [5:0] plen;
    logic [5:0] mpos;       // posicao dentro da mensagem
    logic [5:0] vpos;       // posicao dentro do valor
    logic [7:0] cur_char;
    logic       skip_char;
    logic       last_char;

    always_comb begin
        case (type_r)
            MAX_TEMP: plen = 6'd24;
            MIN_TEMP: plen = 6'd24;
            NEW_SP:   plen = 6'd24;
            OVER:     plen = 6'd28;
            UNDER:    plen = 6'd29;
            default:  plen = 6'd29;
        endcase
    end

    assign mpos = cnt - TLEN;
    assign vpos = cnt - TLEN - plen;

    always_comb begin
        cur_char  = 8'h00;
        skip_char = 1'b0;
        last_char = 1'b0;

        if (cnt < TLEN) begin
            case (cnt)
                6'd0:    cur_char = "[";
                6'd1:    cur_char = {4'h3, time_r[23:20]};
                6'd2:    cur_char = {4'h3, time_r[19:16]};
                6'd3:    cur_char = ":";
                6'd4:    cur_char = {4'h3, time_r[15:12]};
                6'd5:    cur_char = {4'h3, time_r[11:8]};
                6'd6:    cur_char = ":";
                6'd7:    cur_char = {4'h3, time_r[7:4]};
                6'd8:    cur_char = {4'h3, time_r[3:0]};
                6'd9:    cur_char = "]";
                default: cur_char = " ";
            endcase
        end else if (mpos < plen) begin
            case (type_r)
                MAX_TEMP: cur_char = STR_MAX [8*(24-1-mpos) +: 8];
                MIN_TEMP: cur_char = STR_MIN [8*(24-1-mpos) +: 8];
                NEW_SP:   cur_char = STR_SP  [8*(24-1-mpos) +: 8];
                OVER:     cur_char = STR_OVER[8*(28-1-mpos) +: 8];
                UNDER:    cur_char = STR_UNDR[8*(29-1-mpos) +: 8];
                default:  cur_char = STR_OK  [8*(29-1-mpos) +: 8];
            endcase
        end else begin
            case (vpos)
                6'd0: begin cur_char = {4'h3, d_tens}; skip_char = (d_tens == 4'd0); end
                6'd1: cur_char = {4'h3, d_unit};
                6'd2: cur_char = ",";
                6'd3: cur_char = {4'h3, d_dec};
                6'd4: cur_char = "C";
                6'd5: cur_char = 8'h0D;
                default: begin cur_char = 8'h0A; last_char = 1'b1; end
            endcase
        end
    end

    logic [7:0] ascii_data;
    logic       sending;
    logic       sent;

    uart_tx #(.CLKS_PER_BIT(CLKS_PER_BIT)) u_uart_tx (
        .reset   (reset),
        .clock   (clk),
        .data_in (ascii_data),
        .sending (sending),
        .sent    (sent),
        .data_o  (tx)
    );

    typedef enum logic [1:0] {S_IDLE, S_NEXT, S_START, S_WAIT} state_e;
    state_e state;

    assign busy = (state != S_IDLE);

    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            state      <= S_IDLE;
            cnt        <= '0;
            value_r    <= '0;
            time_r     <= '0;
            type_r     <= '0;
            ascii_data <= '0;
            sending    <= 1'b0;
        end else begin
            sending <= 1'b0;

            case (state)
                S_IDLE: begin
                    cnt <= '0;
                    if (update) begin
                        value_r <= value;
                        time_r  <= time_bcd;
                        type_r  <= log_type;
                        state   <= S_NEXT;
                    end
                end

                S_NEXT: begin
                    if (skip_char) begin
                        cnt <= cnt + 1'b1;
                    end else begin
                        ascii_data <= cur_char;
                        state      <= S_START;
                    end
                end

                S_START: begin
                    sending <= 1'b1;
                    state   <= S_WAIT;
                end

                S_WAIT: begin
                    if (sent) begin
                        if (last_char) begin
                            state <= S_IDLE;
                        end else begin
                            cnt   <= cnt + 1'b1;
                            state <= S_NEXT;
                        end
                    end
                end
            endcase
        end
    end

endmodule
