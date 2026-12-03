module conversor_temperatura (
    input  logic        clock,
    input  logic        reset,
    input  logic [7:0]  msb,
    input  logic [7:0]  lsb,
    output logic [11:0] digits_bcd
);

    logic [11:0] mag_r;
    logic        neg_r;
    logic [15:0] mult_r;
    logic [9:0]  tenths_r;

    always_ff @(posedge clock or posedge reset) begin
        if (reset) begin
            neg_r      <= 1'b0;
            mag_r      <= '0;
            mult_r     <= '0;
            tenths_r   <= '0;
            digits_bcd <= '0;
        end else begin
            neg_r  <= msb[7];
            mag_r  <= {msb[6:0], lsb[7:3]};

            mult_r <= neg_r ? 16'd0 : ((mag_r * 16'd5) + 16'd4) >> 3;

            tenths_r <= (mult_r > 16'd999) ? 10'd999 : mult_r[9:0];

            digits_bcd <= { 4'(tenths_r / 10'd100),
                            4'((tenths_r / 10'd10) % 10'd10),
                            4'(tenths_r % 10'd10) };
        end
    end

endmodule
