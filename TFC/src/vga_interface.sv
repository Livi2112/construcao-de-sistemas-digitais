module vga_interface #(parameter LATENCY = 1)(
    
    input  logic clock,
    input  logic reset,
    input  logic [11:0] color_in,
    output logic [3:0]color_red,
    output logic [3:0]color_blue,
    output logic [3:0]color_green,
    output logic vga_hs,
    output logic vga_vs,
    output logic [9:0] pixel_x, pixel_y,
    output logic pixel_tick,
    output logic video_on,
    output logic frame_tick
);

//sinais in shift_reg
logic hs_timing, vs_timing, von_timing;
//sinais out shift_reg
logic hs_delay, vs_delay, von_delay;



vga_timing int_timing(
    .clock (clock),
    .reset (reset),
    .vga_hs (hs_timing),
    .vga_vs (vs_timing),
    .pixel_x (pixel_x),
    .pixel_y (pixel_y),
    .pixel_tick (pixel_tick),
    .frame_tick (frame_tick),
    .video_on (von_timing)
);

assign video_on = von_timing;

shift_reg #(.DATA_WIDTH(3), .SIZE(LATENCY)) int_sreg (
    .clk(clock),
    .en   (pixel_tick),
    .data_i  ({hs_timing, vs_timing, von_timing}),
    .data_o ({hs_delay, vs_delay, von_delay})
);

always_ff @(posedge clock or posedge reset) begin
    if (reset)begin
        vga_hs <= 1'b1;
        vga_vs <= 1'b1;
        color_blue <= 0;
        color_red <= 0;
        color_green <= 0;
    end else begin
            vga_hs <= hs_delay;
            vga_vs <= vs_delay;
            if(von_delay) {color_red, color_green, color_blue} <= color_in;
            else          {color_red, color_green, color_blue} <= 12'h000;
        end


end

endmodule