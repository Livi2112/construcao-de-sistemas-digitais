module edge_detector (
    input logic clk,
    input logic signal_in,
    output logic rise,
    output logic fall
);

logic last = 0

always_ff@(posedge clk) begin
    if(signal_in != last) begin
        if(signal_in) begin
            rise <= 1'b1;
            fall <= 1'b0;
        end
        else begin    
            rise <= 1'b0;      
            fall <= 1'b1;  
        end
    end
    else begin
        rise <= 1'b0;      
        fall <= 1'b0;  
    end
end

endmodule