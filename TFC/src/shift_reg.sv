// Registrador de deslocamento usado como FIFO do historico:
// o dado novo entra na posicao 0 e o mais antigo (posicao SIZE-1) e descartado.
module shift_reg #(
    parameter int DATA_WIDTH = 8,
    parameter int SIZE       = 4
)(
    input  logic                       clk,
    input  logic                       en,
    input  logic [DATA_WIDTH-1:0]      data_i,
    output logic [DATA_WIDTH*SIZE-1:0] data_o
);

    logic [DATA_WIDTH*SIZE-1:0] shift_data = '0;

    assign data_o = shift_data;

    always_ff @(posedge clk) begin
        if (en) begin
            shift_data <= {shift_data[(DATA_WIDTH*(SIZE-1))-1:0], data_i};
        end
    end

endmodule
