module uart_tx #(parameter BAUD_RATE = 9600)
(
    input logic  clock, reset,
    input logic  ps2_clk,
    input logic  ps2_data,
    output logic tx_data,
    output logic tx_done
);

    logic clk_uart;
    logic [7:0] ascii_data;
    logic new_data_flag;
    logic new_data_flag_rise;
    logic new_data_flag_fall;
    logic [7:0] new_data;
    logic sending, sent;

    ps2_to_ASCII ps2_to_ASCII_inst (
        .data_in(new_data),
        .data_out(ascii_data)
    );

    divisor_de_clock #(.METADE_DIVISOR(5208)) divisor_de_clock_controle_display_en (
        .clk_in(clock),
        .clk_out(clk_uart)
    );

    fsm_ps2 fsm_ps2_inst (
        .rst(reset),
        .clk(ps2_clk),
        .data(ps2_data),
        .data_o(new_data),
        .flag(new_data_flag)
    );

    fsm_uart fsm_uart_inst (
        .reset(reset),
        .clock(clk_uart),
        .data_in(ascii_data),
        .data_o(tx_data),
        .sending(sending),
        .sent(sent)
    );

    detector_de_borda fsm_flag_db (
        .s_in(new_data_flag),
        .clk(clock),
        .rise(new_data_flag_rise),
        .fall(new_data_flag_fall)
    );

    always_ff @(posedge clock) begin
        if (new_data_flag)begin
            sending <= 1;
            tx_done <= 0;
        end
        if (sent) begin
            sending <= 0;
            tx_done <= 1;
        end
    end
endmodule