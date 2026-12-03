
module vga_timing (
    input  logic clock,
    input  logic reset,        
    output logic vga_hs,
    output logic vga_vs,
    output logic [9:0] pixel_x, pixel_y,
    output logic pixel_tick,
    output logic video_on,
    output logic frame_tick

);


    localparam int H_ACTIVE = 640;
    localparam int H_FP = 16;
    localparam int H_SYNC = 96;
    localparam int H_BP = 48;
    localparam int H_TOTAL = H_ACTIVE + H_FP + H_SYNC + H_BP;   // 800

    localparam int V_ACTIVE = 480;
    localparam int V_FP     = 10;
    localparam int V_SYNC   = 2;
    localparam int V_BP     = 33;
    localparam int V_TOTAL  = V_ACTIVE + V_FP + V_SYNC + V_BP;   // 525



 
    logic [1:0] div_cnt;
    //counter pra pixel_tick
    always_ff @(posedge clock or posedge reset) begin
        if (reset) div_cnt <= 2'd0;
        else       div_cnt <= div_cnt + 2'd1;
    end

    assign pixel_tick = (div_cnt == 2'd3);
    assign frame_tick = pixel_tick && (pixel_x == 10'd0) && (pixel_y == V_ACTIVE);

    // move pixel a cada clock
    always_ff @(posedge clock or posedge reset) begin
        if (reset) begin
            pixel_x <= '0;
            pixel_y <= '0;
        end else if (pixel_tick) begin
            if (pixel_x == H_TOTAL - 1) begin
                pixel_x <= '0;
                if (pixel_y == V_TOTAL - 1) pixel_y <= '0;
                else                      pixel_y <= pixel_y + 10'd1;
            end else begin
                pixel_x <= pixel_x + 10'd1;
            end
        end
    end



// vsync
assign video_on = (pixel_x < H_ACTIVE) && (pixel_y < V_ACTIVE);
assign vga_hs = ~((pixel_x >= H_ACTIVE + H_FP) && (pixel_x < H_ACTIVE + H_FP + H_SYNC));
assign vga_vs = ~((pixel_y >= V_ACTIVE + V_FP) && (pixel_y < V_ACTIVE + V_FP + V_SYNC));

endmodule
