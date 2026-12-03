module uart_tx
(
    input  logic       reset,
    input  logic       clock,
    input  logic [7:0] data_in,
    input  logic       sending,
    output logic       sent   = 0,
    output logic       data_o = 1
);
    typedef enum logic [1:0] {IDLE, START_BIT, WRITE_DATA, STOP_BIT} state_t;

    state_t state = IDLE;
    logic [2:0] count = 0;
    logic [7:0] reg_o = 0;

    always_ff @(posedge clock or posedge reset) begin
        if (reset) begin
            data_o <= 1;
            state  <= IDLE;
            count  <= 0;
            sent   <= 0;
        end else begin
            case (state)
                IDLE: begin
                    data_o <= 1;
                    if (sending) begin
                        reg_o <= data_in;
                        state <= START_BIT;
                    end
                end
                START_BIT: begin
                    data_o <= 0;
                    count  <= 0;
                    state  <= WRITE_DATA;
                end
                WRITE_DATA: begin
                    data_o <= reg_o[count];
                    if (count == 7) begin
                        state <= STOP_BIT;
                    end
                    else begin
                        count <= count + 1;
                    end
                end
                STOP_BIT: begin
                    data_o <= 1;
                    state  <= IDLE;
                    sent   <= ~sent;
                end
                default: state <= IDLE;
            endcase
        end
    end
endmodule