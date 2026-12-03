module vga_top(
    input  logic clock,
    input  logic cpu_resetn,
    output logic [3:0]color_red,
    output logic [3:0]color_blue,
    output logic [3:0]color_green,
    output logic vga_hs,
    output logic vga_vs
);
logic reset;
assign reset = ~cpu_resetn;
logic [9:0] pixel_x, pixel_y;
logic pixel_tick, video_on, frame_tick;
logic [11:0] color;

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
    .temp_valid(1'b0),
    .temp_atual(10'd253),
    .temp_max(10'd260),
    .temp_min(10'd240),
    .temp_setp(10'd250),
    .ext_min(10'd241),
    .ext_max(10'd262),
    .status(2'b00),
    .time_min(7'd3),
    .time_sec(6'd27),
    .color(color)
);
endmodule
