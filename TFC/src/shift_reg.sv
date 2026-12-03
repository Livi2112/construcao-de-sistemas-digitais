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
            if (SIZE == 1) begin
                shift_data <= data_i;
            end else begin
                shift_data <= {shift_data[(DATA_WIDTH*(SIZE-1))-1:0], data_i};
            end
        end
    end

endmodule