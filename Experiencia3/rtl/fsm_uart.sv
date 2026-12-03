module fsm_uart
(
    input  logic reset,
    input  logic clock,
    input logic  [7:0] data_in,
    input logic sending,
    output logic sent,
    output logic data_o
);
  typedef enum logic [1:0] {
        IDLE,
        START_BIT,
        WRITE_DATA,
        STOP_BIT
    } state_t;

    state_t state = IDLE;
    logic [2:0] count = 0; 

    always_ff @(negedge clock or posedge reset) begin
        if (reset) begin
            state   <= IDLE;
        end 
        
        else begin
                case(state)
                    IDLE: begin
                        if(sending) begin
                            state <= START_BIT;
                        end
                    end
                    START_BIT: begin
                        data_o <= 0;
                        state <= WRITE_DATA;
                    end
                    WRITE_DATA: begin
                        data_o <= data_in[count];
                        count <= count + 1;
                        if (count == 7) begin
                            state <= STOP_BIT;
                            count <= 0;
                        end
                    end
                    STOP_BIT: begin
                        data_o <= 1;
                        state <= IDLE;
                        sent <= 1;
                    end

                endcase 
        
        end



    end

endmodule
