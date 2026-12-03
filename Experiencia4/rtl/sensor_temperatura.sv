module sensor_temperatura (
    input  logic       clock,
    input  logic       reset,
    inout  logic       sda,         
    output logic       scl,         
    output logic [7:0] display,     
    output logic [7:0] display_en   
);

    logic [7:0]  sensor_msb, sensor_lsb;
    logic        sensor_valid;
    logic [11:0] digits_bcd;
    logic [31:0] temp_digits;
    logic        clk_1khz;

    I2C_master #(
        .DEV_ADDR (7'h4B),
        .REG_ADDR (8'h00)
    ) i2c_master (
        .clock      (clock),
        .reset      (reset),
        .sda        (sda),
        .scl        (scl),
        .data_msb   (sensor_msb),
        .data_lsb   (sensor_lsb),
        .data_valid (sensor_valid)
    );

    conversor_temperatura conversor (
        .clock      (clock),
        .reset      (reset),
        .msb        (sensor_msb),
        .lsb        (sensor_lsb),
        .digits_bcd (digits_bcd)
    );

    always_ff @(posedge clock or posedge reset) begin
        if (reset)
            temp_digits <= '0;
        else if (sensor_valid)
            temp_digits <= {4'd11, 4'd11, 4'd11, 4'd11, digits_bcd, 4'd10};
    end

    divisor_de_clock #(.METADE_DIVISOR(50000)) divisor_de_clock_display (
        .clk_in  (clock),
        .clk_out (clk_1khz)
    );

    controlador_display7seg controlador_display7seg (
        .clock      (clk_1khz),
        .digits     (temp_digits),
        .display    (display),
        .display_en (display_en)
    );

endmodule
