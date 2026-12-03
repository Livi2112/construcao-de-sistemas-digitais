// Tempo desde o reset em BCD (HH:MM:SS) e um pulso a cada segundo.
module elapsed_time #(
    parameter int CLK_HZ = 100_000_000
)(
    input  logic        clock,
    input  logic        reset,
    output logic        tick_1s,
    output logic [23:0] time_bcd
);
    logic [$clog2(CLK_HZ)-1:0] count;
    logic [3:0] h1, h0, m1, m0, s1, s0;

    always_ff @(posedge clock or posedge reset) begin
        if (reset) begin
            count   <= '0;
            tick_1s <= 1'b0;
            {h1, h0, m1, m0, s1, s0} <= '0;
        end else begin
            tick_1s <= 1'b0;
            if (count == CLK_HZ - 1) begin
                count   <= '0;
                tick_1s <= 1'b1;
                if (s0 != 4'd9) s0 <= s0 + 4'd1;
                else begin
                    s0 <= '0;
                    if (s1 != 4'd5) s1 <= s1 + 4'd1;
                    else begin
                        s1 <= '0;
                        if (m0 != 4'd9) m0 <= m0 + 4'd1;
                        else begin
                            m0 <= '0;
                            if (m1 != 4'd5) m1 <= m1 + 4'd1;
                            else begin
                                m1 <= '0;
                                if (h0 != 4'd9) h0 <= h0 + 4'd1;
                                else begin
                                    h0 <= '0;
                                    h1 <= (h1 == 4'd9) ? 4'd0 : h1 + 4'd1;
                                end
                            end
                        end
                    end
                end
            end else begin
                count <= count + 1'b1;
            end
        end
    end

    assign time_bcd = {h1, h0, m1, m0, s1, s0};
endmodule
