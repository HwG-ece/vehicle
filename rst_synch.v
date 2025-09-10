module rst_synch (
    input RST_n,   // raw input from push button
    input clk,     // clock
    output reg rst_n    // syncrhronized global reset
);

    reg rst_n_ff;

    always @(negedge clk or negedge RST_n) begin
        if (!RST_n) begin
            rst_n_ff <= 1'b0;
        end
        else begin
            rst_n_ff <= 1'b1;
        end
    end

    always @(negedge clk or negedge RST_n) begin
        if (!RST_n) begin
            rst_n <= 1'b0;
        end
        else begin
            rst_n <= rst_n_ff;
        end
    end

endmodule
