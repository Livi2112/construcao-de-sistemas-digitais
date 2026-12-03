/*
    Divisor de clock: clk_out troca de nivel a cada DIV ciclos de clk_in,
    portanto f(clk_out) = f(clk_in) / (2*DIV).
*/

module clock_div #(parameter int DIV = 2)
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
