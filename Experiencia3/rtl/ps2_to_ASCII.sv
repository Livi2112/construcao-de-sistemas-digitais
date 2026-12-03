module ps2_to_ASCII (
    input  logic [7:0] data_in,
    output logic [7:0] data_out
);

always_comb begin
    case (data_in)
        8'h45:   data_out = 8'h30; 
        8'h16:   data_out = 8'h31; 
        8'h1E:   data_out = 8'h32; 
        8'h26:   data_out = 8'h33; 
        8'h25:   data_out = 8'h34; 
        8'h2E:   data_out = 8'h35; 
        8'h36:   data_out = 8'h36; 
        8'h3D:   data_out = 8'h37; 
        8'h3E:   data_out = 8'h38; 
        8'h46:   data_out = 8'h39; 
        default: data_out = 8'h00; 
    endcase
end

endmodule