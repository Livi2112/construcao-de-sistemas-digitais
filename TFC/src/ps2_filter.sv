// Sincroniza e filtra os sinais do teclado antes do ps2_controller.
// ps2_clk so muda de nivel apos 8 amostras iguais (elimina ruido).
module ps2_filter (
    input  logic clock,
    input  logic ps2_clk_i,
    input  logic ps2_data_i,
    output logic ps2_clk_o = 1'b1,
    output logic ps2_data_o
);
    logic [1:0] clk_sync  = '1;
    logic [1:0] data_sync = '1;
    logic [7:0] history   = '1;

    always_ff @(posedge clock) begin
        clk_sync  <= {clk_sync[0],  ps2_clk_i};
        data_sync <= {data_sync[0], ps2_data_i};
        history   <= {history[6:0], clk_sync[1]};
        if      (history == 8'hFF) ps2_clk_o <= 1'b1;
        else if (history == 8'h00) ps2_clk_o <= 1'b0;
    end

    assign ps2_data_o = data_sync[1];
endmodule
