// Transmissor UART 8N1. CLKS_PER_BIT = f_clock / baud (100 MHz / 115200 = 868).
module uart_tx #(
    parameter int CLKS_PER_BIT = 868
)(
    input  logic       reset,
    input  logic       clock,
    input  logic [7:0] data_in,
    input  logic       sending,       // pulso: inicia a transmissao de data_in
    output logic       sent   = 0,    // pulso: stop bit concluido
    output logic       data_o = 1
);
    typedef enum logic [1:0] {IDLE, START_BIT, WRITE_DATA, STOP_BIT} state_t;

    state_t state = IDLE;
    logic [2:0] count = 0;
    logic [7:0] reg_o = 0;
    logic [$clog2(CLKS_PER_BIT)-1:0] baud_cnt = 0;
    logic bit_end;

    assign bit_end = (baud_cnt == CLKS_PER_BIT - 1);

    always_ff @(posedge clock or posedge reset) begin
        if (reset) begin
            data_o   <= 1;
            state    <= IDLE;
            count    <= 0;
            sent     <= 0;
            reg_o    <= 0;
            baud_cnt <= 0;
        end else begin
            sent <= 0;

            if (state == IDLE || bit_end) baud_cnt <= 0;
            else                          baud_cnt <= baud_cnt + 1'b1;

            case (state)
                IDLE: begin
                    data_o <= 1;
                    if (sending) begin
                        reg_o  <= data_in;
                        data_o <= 0;              // start bit
                        state  <= START_BIT;
                    end
                end
                START_BIT: if (bit_end) begin
                    count  <= 0;
                    data_o <= reg_o[0];
                    state  <= WRITE_DATA;
                end
                WRITE_DATA: if (bit_end) begin
                    if (count == 3'd7) begin
                        data_o <= 1;              // stop bit
                        state  <= STOP_BIT;
                    end else begin
                        count  <= count + 3'd1;
                        data_o <= reg_o[count + 3'd1];
                    end
                end
                STOP_BIT: if (bit_end) begin
                    sent  <= 1;
                    state <= IDLE;
                end
                default: state <= IDLE;
            endcase
        end
    end
endmodule
