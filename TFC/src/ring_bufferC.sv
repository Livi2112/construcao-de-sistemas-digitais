
module ring_buffer #(
    parameter int DEPTH  = 128,
    parameter int TEMP_W = 10
)(
    input  logic clock,
    input  logic reset,
    input  logic rotate,
    input  logic frame_tick,
    input  logic new_valid,
    input  logic [TEMP_W-1:0] new_temp,
    output logic out_valid,
    output logic [TEMP_W-1:0] out_temp,
    output logic [$clog2(DEPTH):0] count
);

    localparam int ENTRY_W = TEMP_W + 1;

    logic [TEMP_W-1:0] pend_temp;
    logic pend;
    logic clearing;
    logic [$clog2(DEPTH):0] clear_count;
    logic insert;
    logic sr_en;
    logic [ENTRY_W-1:0] sr_din;
    logic [ENTRY_W*DEPTH-1:0] sr_dout;
    logic [ENTRY_W-1:0] sr_last;

    // last position
    assign sr_last = sr_dout[ENTRY_W*DEPTH-1 -: ENTRY_W];
    // quando insere
    assign insert = frame_tick && pend && !clearing;
    // quando da enable do shift_reg, para "girar" o anel
    assign sr_en = rotate || insert;

    always_comb begin
        if (clearing)
            sr_din = '0;
        else if (insert)
            sr_din = {1'b1, pend_temp};
        else
            sr_din = sr_last;
    end

    // Buffer circular
    shift_reg #(
        .DATA_WIDTH(ENTRY_W),
        .SIZE(DEPTH)
    ) u_sr (
        .clk(clock),
        .en(sr_en),
        .data_i(sr_din),
        .data_o(sr_dout)
    );

    // saida da last temp
    assign out_valid = !clearing && sr_last[TEMP_W];
    assign out_temp  = clearing ? '0 : sr_last[TEMP_W-1:0];

    always_ff @(posedge clock or posedge reset) begin
        if (reset) begin
            pend        <= 0;
            pend_temp   <= 0;
            clearing    <= 1;
            clear_count <= 0;
            count       <= 0;
        end
        else begin
            // recebe e guarda new temp no pendente 
            if (new_valid) begin
                pend      <= 1;
                pend_temp <= new_temp;
            end
            else if (insert) begin
                pend <= 0;
            end
            // start com 0 no shift_reg
            if (clearing && rotate) begin
                if (clear_count == DEPTH-1) begin
                    clearing    <= 0;
                    clear_count <= 0;
                end
                else begin
                    clear_count <= clear_count + 1;
                end
            end
            if (insert && count < DEPTH)
                count <= count + 1;
        end
    end

endmodule
