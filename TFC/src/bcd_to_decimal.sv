module bcd_to_decimal (
    input  logic [11:0] digits,
    output logic [9:0]  decimal
);

    logic [3:0] d_hund, d_tens, d_unit;

    always_comb begin
        d_hund = digits[11:8];
        d_tens = digits[7:4];
        d_unit = digits[3:0];

        decimal = (d_hund * 10'd100) + (d_tens * 10'd10) + d_unit;
    end

endmodule