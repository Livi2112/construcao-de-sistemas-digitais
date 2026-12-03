module temp_monitor (
    input  logic clock, reset,
    
    input  logic ps2_clk, ps2_data,

    input  logic i2c_sda, i2c_scl,
    
    output logic [6:0] display,
    output logic [7:0] display_en

    output logic uart_tx,
);

// VGA


// PS2
logic new_ps2_data;
logic new_ps2_data_flag;

ps2_controller ps2 (
    .rst(reset), 
    .clk(ps2_clk), 
    .data(ps2_data),
    .data_o(new_ps2_data), 
    .flag(new_ps2_data_flag)
);

logic [7:0] sensor_msb;
logic [7:0] sensor_lsb;
logic sensor_valid;

logic [11:0] digits_bcd;
logic [39:0] temp_digits;
logic [8:0] temp_decimal;
logic [3:0] temp_state;

logic [8:0] temp_hist;
logic [8:0] max_temp;
logic [8:0] min_temp;

I2C_master #(
    .DEV_ADDR (7'h4B),
    .REG_ADDR (8'h00)
) i2c_master (
    .clock      (clock),
    .reset      (reset),
    .sda        (i2c_sda),
    .scl        (i2c_scl),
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

bcd_to_decimal bcd_to_decimal (
    .digits(digits_bcd),
    .decimal(temp_decimal)
);

logger logger(
    .clk(clock),
    .reset(reset),
    .new_temp_decimal(log_temp),
    .update(log_update),
    .log_type(log_type),
    .uart_tx(uart_tx)
)

logic clk_1khz;

clock_div #(.DIV(100000)) divisor_de_clock_display (
    .clk_in  (clock),
    .clk_out (clk_1khz)
);

display7seg_controller controlador_display7seg (
    .clock      (clk_1khz),
    .digits     (temp_digits),
    .dots       ({8'b00000100})
    .display    (display),
    .display_en (display_en)
);

always_ff@(posedge clk) begin
    log_update <= 1'b0;
    if(sensor_valid) begin
        if(temp_decimal > (temp_hist + 9'd10)) begin
            if(temp_state != 4'hb) begin
                log_update <= 1'b1;
                log_type   <= 3'd3;
                log_temp   <= temp_decimal;
            end
            temp_state <= 4'hb;
        end
        else if(temp_decimal < (temp_hist + 9'd10))begin
            if(temp_state != 4'hd) begin
                log_update <= 1'b1;
                log_type   <= 3'd4;
                log_temp   <= temp_decimal;
            end
            temp_state <= 4'hd;
        end
        else begin
            if(temp_state != 4'hc) begin
                log_update <= 1'b1;
                log_type   <= 3'd5;
                log_temp   <= temp_decimal;
            end
            temp_state <= 4'hc;
        end
        
        temp_digits <= {temp_state, temp_state, temp_state, temp_state, digits_bcd, 4'hE};
    end
end


// UART

// D7S




endmodule