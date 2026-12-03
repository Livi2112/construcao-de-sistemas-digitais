module status_monitor (
    input  logic       clock,
    input  logic       reset,
    input  logic       sample,          
    input  logic       new_limits,
    input  logic [9:0] temperature,
    input  logic [9:0] limit_low,
    input  logic [9:0] limit_high,
    output logic [1:0] status,
    output logic       changed
);
    typedef enum logic [1:0] {
        ST_INIT  = 2'd0,
        ST_UNDER = 2'd1,
        ST_OK    = 2'd2,
        ST_OVER  = 2'd3
    } status_t;

    status_t state, next_state;

    always_comb begin
        next_state = state;
        if (sample || (new_limits && state != ST_INIT)) begin
            if      (temperature > limit_high) next_state = ST_OVER;
            else if (temperature < limit_low)  next_state = ST_UNDER;
            else                               next_state = ST_OK;
        end
    end

    always_ff @(posedge clock or posedge reset) begin
        if (reset) begin
            state   <= ST_INIT;
            changed <= 1'b0;
        end else begin
            state   <= next_state;
            changed <= (next_state != state);
        end
    end

    assign status = state;
endmodule
