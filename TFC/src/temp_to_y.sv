module temp_to_y #(parameter GRAPH_Y1, parameter GRAPH_H)(

    input  logic [9:0] temp,
    output logic [9:0] y
);

always_comb begin
    if((temp >> 1) > GRAPH_H) y = 10'(GRAPH_Y1 - 1);
    else y = 10'(GRAPH_Y1 - (temp >> 1));
end

endmodule