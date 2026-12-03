module logger (
    input  logic        clk,
    input  logic        reset,
    input  logic [8:0]  new_temp_decimal,
    input  logic        update,
    input  logic [2:0]  log_type,
    output logic        uart_tx
);

    typedef enum logic [2:0] {
        MAX_TEMP = 3'd0,
        MIN_TEMP = 3'd1,
        NEW_HIST = 3'd2,
        OVER     = 3'd3,
        UNDER    = 3'd4,
        OK       = 3'd5
    } log_type_e;

    localparam logic [8*24-1:0] STR_MAX  = "Nova temperatura maxima ";
    localparam logic [8*24-1:0] STR_MIN  = "Nova temperatura minima ";
    localparam logic [8*31-1:0] STR_HIST = "Faixa de histerese atualizada: ";
    localparam logic [8*28-1:0] STR_OVER = "Temperatura acima da faixa: ";
    localparam logic [8*29-1:0] STR_UNDR = "Temperatura abaixo da faixa: ";
    localparam logic [8*29-1:0] STR_OK   = "Temperatura dentro da faixa: ";

    logic [8:0] temp_r;
    logic [2:0] type_r;

    logic [3:0] d_tens, d_unit, d_dec;
    always_comb begin
        d_tens = 4'(temp_r / 100);
        d_unit = 4'((temp_r / 10) % 10);
        d_dec  = 4'(temp_r % 10);
    end

    logic [5:0] cnt;
    logic [5:0] plen;
    logic [5:0] tpos;       
    logic [7:0] cur_char;
    logic       skip_char;
    logic       last_char;

    always_comb begin
        case (type_r)
            MAX_TEMP: plen = 6'd24;
            MIN_TEMP: plen = 6'd24;
            NEW_HIST: plen = 6'd31;
            OVER:     plen = 6'd28;
            UNDER:    plen = 6'd29;
            default:  plen = 6'd29;
        endcase
    end

    assign tpos = cnt - plen;

    always_comb begin
        cur_char  = 8'h00;
        skip_char = 1'b0;
        last_char = 1'b0;

        if (cnt < plen) begin
            case (type_r)
                MAX_TEMP: cur_char = STR_MAX [8*(24-1-cnt) +: 8];
                MIN_TEMP: cur_char = STR_MIN [8*(24-1-cnt) +: 8];
                NEW_HIST: cur_char = STR_HIST[8*(31-1-cnt) +: 8];
                OVER:     cur_char = STR_OVER[8*(28-1-cnt) +: 8];
                UNDER:    cur_char = STR_UNDR[8*(29-1-cnt) +: 8];
                default:  cur_char = STR_OK  [8*(29-1-cnt) +: 8];
            endcase
        end else begin
            case (tpos)
                6'd0: begin cur_char = 8'h30 + {4'h0, d_tens}; skip_char = (d_tens == 4'd0); end
                6'd1: cur_char = 8'h30 + {4'h0, d_unit};
                6'd2: cur_char = ",";
                6'd3: cur_char = 8'h30 + {4'h0, d_dec};
                6'd4: cur_char = "C";
                6'd5: cur_char = 8'h0D;
                6'd6: begin cur_char = 8'h0A; last_char = 1'b1; end
                default: cur_char = 8'h00;
            endcase
        end
    end

    logic [7:0] ascii_data;
    logic       sending;
    logic       sent;
    logic       tx_data;

    uart_tx u_uart_tx (
        .reset   (reset),
        .clock   (clk),
        .data_in (ascii_data),
        .data_o  (tx_data),
        .sending (sending),
        .sent    (sent)
    );

    assign uart_tx = tx_data;

    typedef enum logic [1:0] {S_IDLE, S_NEXT, S_START, S_WAIT} state_e;
    state_e state;

    always_ff @(posedge clk) begin
        if (reset) begin
            state      <= S_IDLE;
            cnt        <= '0;
            temp_r     <= '0;
            type_r     <= '0;
            ascii_data <= '0;
            sending    <= 1'b0;
        end else begin
            sending <= 1'b0;

            case (state)
                S_IDLE: begin
                    cnt <= '0;
                    if (update) begin
                        temp_r <= new_temp_decimal;
                        type_r <= log_type;
                        state  <= S_NEXT;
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