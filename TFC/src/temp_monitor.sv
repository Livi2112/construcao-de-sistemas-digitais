module temp_monitor #(
    parameter CLK_HZ         = 100000000,
    parameter BAUD           = 115200,
    parameter I2C_CLK_DIV    = 250,
    parameter I2C_WAIT_TICKS = 200000,
    parameter DISPLAY_DIV    = 100000,
    parameter HIST_SIZE      = 100
)(
    input  logic       clock,
    input  logic       reset,

    input  logic       ps2_clk,
    input  logic       ps2_data,

    inout  wire        i2c_sda,
    output logic       i2c_scl,

    output logic [7:0] display,
    output logic [7:0] display_en,

    output logic       uart_txd,

    output logic[3:0] color_red,
    output logic[3:0] color_green,
    output logic[3:0] color_blue,
    output logic vga_hs,
    output logic vga_vs
);

// ---------------- Reset: assercao assincrona, liberacao sincrona ----------------
logic [1:0] rst_pipe = '1;
logic       rst;

always_ff @(posedge clock or posedge reset) begin
    if (reset) rst_pipe <= '1;
    else       rst_pipe <= {rst_pipe[0], 1'b0};
end

assign rst = rst_pipe[1];

// ---------------- Teclado PS/2 e set point (sem ps2_filter) ----------------
logic [7:0] ps2_code;
logic       ps2_flag;

ps2_controller u_ps2 (
    .rst    (rst),
    .clk    (ps2_clk),
    .data   (ps2_data),
    .data_o (ps2_code),
    .flag   (ps2_flag)
);

logic [9:0]  set_point, limit_low, limit_high;
logic        new_set_point, entering;
logic [11:0] entry_digits;

hist_changer u_hist_changer (
    .clock         (clock),
    .reset         (rst),
    .ps2_code      (ps2_code),
    .ps2_flag      (ps2_flag),
    .set_point     (set_point),
    .limit_low     (limit_low),
    .limit_high    (limit_high),
    .new_set_point (new_set_point),
    .entering      (entering),
    .entry_digits  (entry_digits)
);

// ---------------- Sensor de temperatura (ADT7420) ----------------
logic [7:0]  sensor_msb, sensor_lsb;
logic        sensor_valid;
logic [11:0] digits_bcd;
logic [9:0]  temp_decimal;

I2C_master #(
    .CLK_DIV    (I2C_CLK_DIV),
    .WAIT_TICKS (I2C_WAIT_TICKS),
    .DEV_ADDR   (7'h4B),
    .REG_ADDR   (8'h00)
) u_i2c_master (
    .clock      (clock),
    .reset      (rst),
    .sda        (i2c_sda),
    .scl        (i2c_scl),
    .data_msb   (sensor_msb),
    .data_lsb   (sensor_lsb),
    .data_valid (sensor_valid)
);

conversor_temperatura u_conversor (
    .clock      (clock),
    .reset      (rst),
    .msb        (sensor_msb),
    .lsb        (sensor_lsb),
    .digits_bcd (digits_bcd)
);

bcd_to_decimal u_bcd_to_decimal (
    .digits  (digits_bcd),
    .decimal (temp_decimal)
);

// Registra a leitura somente quando a transacao I2C termina com sucesso
logic [9:0]  temperature;
logic [11:0] temperature_bcd;
logic        sample;

always_ff @(posedge clock or posedge rst) begin
    if (rst) begin
        temperature     <= '0;
        temperature_bcd <= '0;
        sample          <= 1'b0;
    end else begin
        sample <= sensor_valid;
        if (sensor_valid) begin
            temperature     <= temp_decimal;
            temperature_bcd <= digits_bcd;
        end
    end
end

// ---------------- Status e extremos ----------------
logic [1:0] status;
logic       status_changed;

status_monitor u_status (
    .clock       (clock),
    .reset       (rst),
    .sample      (sample),
    .new_limits  (new_set_point),
    .temperature (temperature),
    .limit_low   (limit_low),
    .limit_high  (limit_high),
    .status      (status),
    .changed     (status_changed)
);

logic       extremes_valid, new_min, new_max;
logic [9:0] min_temp, max_temp;

min_max u_min_max (
    .clock       (clock),
    .reset       (rst),
    .sample      (sample),
    .temperature (temperature),
    .valid       (extremes_valid),
    .min_temp    (min_temp),
    .max_temp    (max_temp),
    .new_min     (new_min),
    .new_max     (new_max)
);

// ---------------- Tempo e historico (FIFO do grafico) ----------------
logic        tick_1s;
logic [23:0] time_bcd;

elapsed_time #(.CLK_HZ(CLK_HZ)) u_time (
    .clock    (clock),
    .reset    (rst),
    .tick_1s  (tick_1s),
    .time_bcd (time_bcd)
);

logic                        hist_push;
logic [10*HIST_SIZE-1:0]     history;     // [9:0] = ponto mais recente
logic [$clog2(HIST_SIZE+1)-1:0] history_count;

assign hist_push = tick_1s && extremes_valid;    // 1 ponto por segundo

shift_reg #(.DATA_WIDTH(10), .SIZE(HIST_SIZE)) u_history (
    .clk    (clock),
    .en     (hist_push),
    .data_i (temperature),
    .data_o (history)
);

always_ff @(posedge clock or posedge rst) begin
    if (rst)                                          history_count <= '0;
    else if (hist_push && history_count < HIST_SIZE)  history_count <= history_count + 1'b1;
end

// ---------------- Log via UART (com sistema de pendências para não perder dados) ----------------
logic       log_busy, log_update;
logic [2:0] log_type;
logic [9:0] log_value;
logic [2:0] st_type;

always_comb begin
    case (status)
        2'd3:    st_type = 3'd3;   // ACIMA
        2'd1:    st_type = 3'd4;   // ABAIXO
        default: st_type = 3'd5;   // NORMAL
    endcase
end

// Detectores de borda para capturar os eventos
logic new_set_point_d, sp_event;
logic status_changed_d, st_event;
logic new_max_d, max_event;
logic new_min_d, min_event;

always_ff @(posedge clock or posedge reset) begin
    if (reset) begin
        new_set_point_d  <= 1'b0;
        status_changed_d <= 1'b0;
        new_max_d        <= 1'b0;
        new_min_d        <= 1'b0;
    end else begin
        new_set_point_d  <= new_set_point;
        status_changed_d <= status_changed;
        new_max_d        <= new_max;
        new_min_d        <= new_min;
    end
end

assign sp_event  = new_set_point && !new_set_point_d;
assign st_event  = status_changed && !status_changed_d;
assign max_event = new_max && !new_max_d;
assign min_event = new_min && !new_min_d;

// Registradores de pendência (guardam o evento até a UART conseguir enviar)
logic       sp_pend, st_pend, max_pend, min_pend;
logic [9:0] sp_val, st_val, max_val, min_val;
logic [2:0] st_type_val;

always_ff @(posedge clock or posedge reset) begin
    if (reset) begin
        sp_pend     <= 1'b0; sp_val     <= '0;
        st_pend     <= 1'b0; st_val     <= '0; st_type_val <= '0;
        max_pend    <= 1'b0; max_val    <= '0;
        min_pend    <= 1'b0; min_val    <= '0;
    end else begin
        // Captura e trava o evento quando ele ocorre
        if (sp_event)  begin sp_pend  <= 1'b1; sp_val  <= set_point; end
        if (st_event)  begin st_pend  <= 1'b1; st_val  <= temperature; st_type_val <= st_type; end
        if (max_event) begin max_pend <= 1'b1; max_val <= max_temp; end
        if (min_event) begin min_pend <= 1'b1; min_val <= min_temp; end

        // Limpa a pendência apenas quando o logger aceitar o envio (log_update)
        if (log_update) begin
            if      (log_type == 3'd2) sp_pend  <= 1'b0;
            else if (log_type >= 3'd3) st_pend  <= 1'b0;
            else if (log_type == 3'd0) max_pend <= 1'b0;
            else if (log_type == 3'd1) min_pend <= 1'b0;
        end
    end
end

// Arbitragem: envia a próxima pendência assim que o logger estiver livre (!log_busy)
always_comb begin
    log_update = 1'b0;
    log_type   = '0;
    log_value  = '0;

    if (!log_busy) begin
        if (sp_pend) begin
            log_update = 1'b1;
            log_type   = 3'd2;
            log_value  = sp_val;
        end else if (st_pend) begin
            log_update = 1'b1;
            log_type   = st_type_val;
            log_value  = st_val;
        end else if (max_pend) begin
            log_update = 1'b1;
            log_type   = 3'd0;
            log_value  = max_val;
        end else if (min_pend) begin
            log_update = 1'b1;
            log_type   = 3'd1;
            log_value  = min_val;
        end
    end
end

logger #(.CLKS_PER_BIT(CLK_HZ / BAUD)) u_logger (
    .clk      (clock),
    .reset    (rst),
    .value    (log_value),
    .time_bcd (time_bcd),
    .update   (log_update),
    .log_type (log_type),
    .busy     (log_busy),
    .tx       (uart_txd)
);

// ---------------- Displays de 7 segmentos ----------------
logic [3:0]  status_code;
logic [31:0] display_digits;
logic [7:0]  display_dots;

always_comb begin
    case (status)
        2'd3:    status_code = 4'hB;    // ACIMA:  traco superior
        2'd2:    status_code = 4'hC;    // NORMAL: traco central
        2'd1:    status_code = 4'hD;    // ABAIXO: traco inferior
        default: status_code = 4'hE;    // sem leitura
    endcase
end

// Registrado para evitar glitches na passagem ao clock do display
always_ff @(posedge clock) begin
    if (entering) begin
        display_digits <= {4'hE, entry_digits, temperature_bcd, 4'hE};
        display_dots   <= 8'b0010_0100;
    end else begin
        display_digits <= {{4{status_code}}, temperature_bcd, 4'hE};
        display_dots   <= 8'b0000_0100;
    end
end

logic clk_display;

clock_div #(.DIV(DISPLAY_DIV)) u_div_display (
    .clk_in  (clock),
    .clk_out (clk_display)
);

display7seg_controller u_display (
    .clock      (clk_display),
    .digits     (display_digits),
    .dots       (display_dots),
    .display    (display),
    .display_en (display_en)
);

logic [9:0] pixel_x, pixel_y;
logic pixel_tick, video_on, frame_tick;
logic [11:0] color;

logic [9:0]time_min_dec;
logic [9:0]time_seg_dec;

bcd_to_decimal u_bcd_to_decimal_min (
    .digits  (time_bcd[15:8]),
    .decimal (time_min_dec)
);

bcd_to_decimal u_bcd_to_decimal_seg (
    .digits  (time_bcd[7:0]),
    .decimal (time_seg_dec)
);

vga_interface #(.LATENCY(1)) top_vga (
    .clock(clock), .reset(reset), .color_in(color),
    .color_red(color_red), .color_green(color_green), .color_blue(color_blue),
    .vga_hs(vga_hs), .vga_vs(vga_vs),
    .pixel_x(pixel_x), .pixel_y(pixel_y),
    .pixel_tick(pixel_tick), .video_on(video_on), .frame_tick(frame_tick)
);

controlador_grafico top_graf (
    .clock(clock), .reset(reset),
    .pixel_tick(pixel_tick), .frame_tick(frame_tick),
    .pixel_x(pixel_x), .pixel_y(pixel_y),
    .temp_valid(sensor_valid),
    .temp_atual(temperature),
    .temp_max(set_point+10'd10),
    .temp_min(set_point-10'd10),
    .temp_setp(set_point),
    .ext_min(min_temp),
    .ext_max(max_temp),
    .status(status),
    .time_min(time_min_dec),
    .time_sec(time_seg_dec),
    .color(color)
);

endmodule