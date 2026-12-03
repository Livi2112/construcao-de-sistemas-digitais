/*
    WARNING!
    Odd input will be rounded down!
*/

module clock_div #(parameter DIV)
(
    input  logic clk_in,
    output logic clk_out = 0
);

logic [$clog2(DIV)-1:0] count = 0;

always_ff @(posedge clk_in) begin
    if (count < DIV-1) begin
        count <= count + 1;
    end else begin
        count <= 0;
        clk_out <= ~clk_out;
    end
end

endmodule