module SPI_mnrch (
    input snd, MISO, clk, rst_n,
    input [15:0] cmd,
    output logic done, SS_n, SCLK, MOSI,
    output logic [15:0] resp
);

typedef enum logic [1:0] { IDLE, SHIFT, DONE } state_t;
state_t state, nxt_state;

logic shift, full, done16;
logic init, ld_SCLK, set_done;

logic [4:0] SCLK_cnt, bit_cnt;

// SCLK计数逻辑
always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)
        SCLK_cnt <= 5'h00;
    else begin
        if (ld_SCLK)
            SCLK_cnt <= 5'b10111;
        else
            SCLK_cnt <= SCLK_cnt + 1;
    end
end

assign shift = (SCLK_cnt == 5'b10001);
assign full = (SCLK_cnt == 5'b11111);
assign SCLK = SCLK_cnt[4];

// resp更新逻辑
always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) 
        resp <= 16'h0000;
    else begin
        if (init)
            resp <= cmd;
        else if (shift)
            resp <= {resp[14:0], MISO};
    end
end

assign MOSI = resp[15];

// SS_n信号控制逻辑
always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)
        SS_n <= 1'b1;
    else if (init)
        SS_n <= 1'b0;
    else if (set_done)
        SS_n <= 1'b1;
end

// bit_cnt位计数逻辑
always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)
        bit_cnt <= 5'h00;
    else begin
        if (init)
            bit_cnt <= 5'b00000;
        else if (shift)
            bit_cnt <= bit_cnt + 1;
    end
end

assign done16 = bit_cnt[4];

// done信号更新逻辑
always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)
        done <= 1'b0;
    else begin
        if (init)
            done <= 1'b0;
        else if (set_done)
            done <= 1'b1;
    end
end

// 状态更新逻辑
always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)
        state <= IDLE;
    else 
        state <= nxt_state;
end

always_comb begin
    init = 1'b0;
    ld_SCLK = 1'b0;
    set_done = 1'b0;
    nxt_state = state;
    case (state)
        IDLE: begin
            if (snd) begin
                init = 1'b1;
                nxt_state = SHIFT;
            end else
                ld_SCLK = 1'b1;
        end

        SHIFT: begin
            if (done16)
                nxt_state = DONE;
        end

        DONE: begin
            if (full) begin
                set_done = 1'b1;
                ld_SCLK = 1'b1;
                nxt_state = IDLE;
            end
        end
    endcase
end

endmodule
