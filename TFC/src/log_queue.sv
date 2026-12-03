// Fila de eventos: guarda valor e instante de cada evento ate o logger ficar livre.
// Ha uma posicao por categoria; prioridade: set point, status, maxima, minima.
module log_queue (
    input  logic        clock,
    input  logic        reset,
    input  logic [23:0] time_bcd,

    input  logic        sp_event,
    input  logic [9:0]  set_point,
    input  logic        status_event,
    input  logic [1:0]  status,
    input  logic [9:0]  temperature,
    input  logic        max_event,
    input  logic [9:0]  max_temp,
    input  logic        min_event,
    input  logic [9:0]  min_temp,

    input  logic        busy,
    output logic        update,
    output logic [2:0]  log_type,
    output logic [9:0]  value,
    output logic [23:0] log_time
);
    logic        sp_pend, st_pend, max_pend, min_pend;
    logic [9:0]  sp_val,  st_val,  max_val,  min_val;
    logic [23:0] sp_time, st_time, max_time, min_time;
    logic [2:0]  st_type;

    always_ff @(posedge clock or posedge reset) begin
        if (reset) begin
            {sp_pend, st_pend, max_pend, min_pend} <= '0;
            {sp_val,  st_val,  max_val,  min_val}  <= '0;
            {sp_time, st_time, max_time, min_time} <= '0;
            st_type  <= '0;
            update   <= 1'b0;
            log_type <= '0;
            value    <= '0;
            log_time <= '0;
        end else begin
            update <= 1'b0;

            // Despacho
            if (!busy && !update) begin
                if (sp_pend) begin
                    update <= 1'b1; log_type <= 3'd2; value <= sp_val;  log_time <= sp_time;
                    sp_pend <= 1'b0;
                end else if (st_pend) begin
                    update <= 1'b1; log_type <= st_type; value <= st_val; log_time <= st_time;
                    st_pend <= 1'b0;
                end else if (max_pend) begin
                    update <= 1'b1; log_type <= 3'd0; value <= max_val; log_time <= max_time;
                    max_pend <= 1'b0;
                end else if (min_pend) begin
                    update <= 1'b1; log_type <= 3'd1; value <= min_val; log_time <= min_time;
                    min_pend <= 1'b0;
                end
            end

            // Captura (vem depois do despacho para nunca perder um evento novo)
            if (sp_event) begin
                sp_pend <= 1'b1; sp_val <= set_point; sp_time <= time_bcd;
            end
            if (status_event) begin
                st_pend <= 1'b1; st_val <= temperature; st_time <= time_bcd;
                case (status)
                    2'd3:    st_type <= 3'd3;   // ACIMA
                    2'd1:    st_type <= 3'd4;   // ABAIXO
                    default: st_type <= 3'd5;   // NORMAL
                endcase
            end
            if (max_event) begin
                max_pend <= 1'b1; max_val <= max_temp; max_time <= time_bcd;
            end
            if (min_event) begin
                min_pend <= 1'b1; min_val <= min_temp; min_time <= time_bcd;
            end
        end
    end
endmodule
