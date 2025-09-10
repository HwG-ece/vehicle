module UART_tx (
    input logic clk,
    input logic rst_n,
    input logic trmt,
    input logic [7:0] tx_data,
    output logic TX,
    output logic tx_done
);

    // States
    typedef enum logic {IDLE, TRANS} state_t;
    state_t state, next_state;

    // Registers
    reg [11:0] baud_cnt;
    reg [3:0] bit_cnt;
    reg [8:0] tx_shift_reg;
    reg shift,  set_done;
    reg transmitting;
    reg init;

    // Baud rate generation: 50MHz / 19200 baud = 2604
    localparam BAUD = 12'd2604;

    // Baud counter
    always_ff @(posedge clk) begin
          if (init | shift == 1)
          baud_cnt <= 0;
          else if (transmitting == 1)
          baud_cnt <= baud_cnt + 1;
    end


assign shift = (baud_cnt == BAUD - 1) ? 1 : 0;

    // Bit counter
    always_ff @(posedge clk) begin
        if (init == 1)
            bit_cnt <= 0;
        else if (shift)
            bit_cnt <= bit_cnt + 1;
    end

    // Shift register
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            tx_shift_reg <= 9'b111111111;
        else if (init)
            tx_shift_reg <= {tx_data, 1'b0};
        else if (shift)
            tx_shift_reg <= {1'b1, tx_shift_reg[8:1]};
    end

    // tx_done flip-flop
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            tx_done <= 1'b0;
        else if (set_done)
            tx_done <= 1'b1;
        else if (init)
            tx_done <= 1'b0;
    end

    // State flop
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            state <= IDLE;
        else
            state <= next_state;
    end

    // Next state logic
    always_comb begin
       
        set_done = 0;
        transmitting = 0;
        init = 0;

        next_state = state;
        case (state)
            IDLE: begin
                if (trmt) begin
                    set_done = 0;
                    transmitting = 0;
                    init = 1;
                    next_state = TRANS;
                end
             end
            TRANS: begin
                if (bit_cnt < 4'b1010 ) begin
                    transmitting = 1;
                    init = 0;
                end
                else if (bit_cnt == 4'b1010) begin
                    transmitting = 0;
                    set_done = 1;
                    next_state = IDLE;
                end
            end
           
        endcase
    end

    // Output logic
    assign TX = tx_shift_reg[0];

endmodule
