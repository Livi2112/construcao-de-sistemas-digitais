// Temperaturas extremas desde o ultimo reset.
module min_max (
    input  logic       clock,
    input  logic       reset,
    input  logic       sample,
    input  logic [9:0] temperature,
    output logic       valid,
    output logic [9:0] min_temp,
    output logic [9:0] max_temp,
    output logic       new_min,         // pulso
    output logic       new_max          // pulso
);
    always_ff @(posedge clock or posedge reset) begin
        if (reset) begin
            valid    <= 1'b0;
            min_temp <= '0;
            max_temp <= '0;
            new_min  <= 1'b0;
            new_max  <= 1'b0;
        end else begin
            new_min <= 1'b0;
            new_max <= 1'b0;
            if (sample) begin
                valid <= 1'b1;
                if (!valid || temperature < min_temp) begin
                    min_temp <= temperature;
                    new_min  <= 1'b1;
                end
                if (!valid || temperature > max_temp) begin
                    max_temp <= temperature;
                    new_max  <= 1'b1;
                end
            end
        end
    end
endmodule
