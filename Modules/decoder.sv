module decoder #(
    parameter int IN_WIDTH = 8
)(
    input  logic [IN_WIDTH-1:0] data_in,
    output logic [(1 << IN_WIDTH)-1:0] data_out
);

assign data_out = ((1 << IN_WIDTH)'(1)) << data_in;

endmodule
