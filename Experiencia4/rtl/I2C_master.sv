module I2C_master #(
    parameter int CLK_DIV    = 250,
    parameter int WAIT_TICKS = 200_000,
    parameter logic [6:0] DEV_ADDR   = 7'h4B,
    parameter logic [7:0] REG_ADDR   = 8'h00
)(
    input  logic clock,
    input  logic reset,
    inout  logic sda,
    output logic scl,
    output logic [7:0] data_msb,
    output logic [7:0] data_lsb,
    output logic data_valid
);

    localparam logic [7:0] ADDR_W = {DEV_ADDR, 1'b0};
    localparam logic [7:0] ADDR_R = {DEV_ADDR, 1'b1};

    logic sda_low;                 
    logic sda_ff1, sda_sync;       

    logic [7:0] tick_cnt;
    logic tick;                  

    typedef enum logic 
    {
        ST_WAIT, 
        ST_RUN
    } state_t;
 
    state_t state;

    typedef enum logic [1:0] 
    {
        OP_START,
        OP_WRITE,
        OP_READ,
        OP_STOP
    } op_t;

    op_t op;

    logic [2:0]  step;
    logic [1:0]  phase;
    logic [3:0]  bit_cnt;
    logic [17:0] wait_cnt;
    logic err;
    logic [7:0]  tx_byte;
    logic [7:0]  rx_shift;

    assign sda = sda_low ? 1'b0 : 1'bz;

    always_ff @(posedge clock or posedge reset) begin
        if (reset) begin
            sda_ff1  <= 1'b1;
            sda_sync <= 1'b1;
        end else begin
            sda_ff1  <= sda;
            sda_sync <= sda_ff1;
        end
    end

    always_ff @(posedge clock or posedge reset) begin
        if (reset) begin
            tick_cnt <= '0;
            tick     <= 1'b0;
        end else if (tick_cnt == CLK_DIV - 1) begin
            tick_cnt <= '0;
            tick     <= 1'b1;
        end else begin
            tick_cnt <= tick_cnt + 1'b1;
            tick     <= 1'b0;
        end
    end

    always_comb begin
        case (step)
            3'd0, 3'd3:        op = OP_START;
            3'd1, 3'd2, 3'd4:  op = OP_WRITE;
            3'd5, 3'd6:        op = OP_READ;
            default:           op = OP_STOP;
        endcase

        case (step)
            3'd1:    tx_byte = ADDR_W;
            3'd2:    tx_byte = REG_ADDR;
            3'd4:    tx_byte = ADDR_R;
            default: tx_byte = 8'h00;
        endcase
    end

    always_ff @(posedge clock or posedge reset) begin
        if (reset) begin
            scl        <= 1'b1;
            sda_low    <= 1'b0;
            state      <= ST_WAIT;
            step       <= '0;
            phase      <= '0;
            bit_cnt    <= '0;
            wait_cnt   <= '0;
            err        <= 1'b0;
            rx_shift   <= '0;
            data_msb   <= '0;
            data_lsb   <= '0;
            data_valid <= 1'b0;
        end else begin
            data_valid <= 1'b0;

            if (tick) begin
                case (state)

                ST_WAIT: begin
                    scl     <= 1'b1;
                    sda_low <= 1'b0;
                    if (wait_cnt == WAIT_TICKS - 1) begin
                        wait_cnt <= '0;
                        step     <= '0;
                        phase    <= '0;
                        bit_cnt  <= '0;
                        err      <= 1'b0;
                        state    <= ST_RUN;
                    end else begin
                        wait_cnt <= wait_cnt + 1'b1;
                    end
                end

                ST_RUN: begin
                    phase <= phase + 2'd1;   

                    case (op)

                    OP_START: begin
                        case (phase)
                            2'd0: sda_low <= 1'b0;   
                            2'd1: scl     <= 1'b1;   
                            2'd2: sda_low <= 1'b1;   
                            2'd3: begin
                                scl  <= 1'b0;
                                step <= step + 3'd1;
                            end
                        endcase
                    end

                    OP_WRITE: begin
                        case (phase)
                            2'd0: sda_low <= (bit_cnt == 4'd8) ? 1'b0 : ~tx_byte[3'd7 - bit_cnt[2:0]];
                            2'd1: scl <= 1'b1;
                            2'd2: if (bit_cnt == 4'd8 && sda_sync) err <= 1'b1; 
                            2'd3: begin
                                scl <= 1'b0;
                                if (bit_cnt == 4'd8) begin
                                    bit_cnt <= '0;
                                    step    <= err ? 3'd7 : step + 3'd1;
                                end else begin
                                    bit_cnt <= bit_cnt + 4'd1;
                                end
                            end
                        endcase
                    end

                    OP_READ: begin
                        case (phase)
                            2'd0: sda_low <= (bit_cnt == 4'd8) ? (step == 3'd5) : 1'b0;
                            2'd1: scl <= 1'b1;
                            2'd2: if (bit_cnt < 4'd8) rx_shift <= {rx_shift[6:0], sda_sync};
                            2'd3: begin
                                scl <= 1'b0;
                                if (bit_cnt == 4'd8) begin
                                    bit_cnt <= '0;
                                    step    <= step + 3'd1;
                                    if (step == 3'd5) data_msb <= rx_shift;
                                    else              data_lsb <= rx_shift;
                                end else begin
                                    bit_cnt <= bit_cnt + 4'd1;
                                end
                            end
                        endcase
                    end

                    OP_STOP: begin
                        case (phase)
                            2'd0: sda_low <= 1'b1; 
                            2'd1: scl     <= 1'b1;
                            2'd2: sda_low <= 1'b0;
                            2'd3: begin
                                state <= ST_WAIT;
                                if (!err) data_valid <= 1'b1;
                            end
                        endcase
                    end

                    endcase
                end

                endcase
            end
        end
    end

endmodule
