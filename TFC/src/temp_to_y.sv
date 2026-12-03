module temp_to_y #(parameter GRAPH_Y1, paramenter GRAPH_H)(

    input  logic [9:0] temp;
    output logic [9:0] y;
);

always_ff begin
    if((temp >> 1) > GRAPH_H) y = 10'(GRAPH_Y1 - 1);
    else y = 10'(GRAPH_Y1 - (temp_atual >> 1));
end

endmodule