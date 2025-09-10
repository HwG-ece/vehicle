module sponge #(parameter FAST_SIM = 1)(
  input  clk, rst_n,
  input  logic go,
  output logic piezo, piezo_n
);
    logic [23:0] duration;
    logic [15:0] freq;
    logic [4:0] increment;   // increment of timer
    logic [23:0] timer;
    logic [15:0] counter;
    logic timer_full;

    localparam D7_freq_cnt = 15'd21286; // 2349
    localparam E7_freq_cnt = 15'd18961; // 2637
    localparam F7_freq_cnt = 15'd17895; // 2794
    localparam A6_freq_cnt = 15'd28409; // 1760

    // Create increment
    generate 
        if (FAST_SIM) 
            assign increment = 5'b10000;    // Increment by 16 when FAST_SIM is true
        else 
            assign increment = 5'b00001;    // Increment by 1 when FAST_SIM is flase
    endgenerate

    assign timer_full = (timer == duration);
    assign counter_full = (counter == freq);

    // timer
	always_ff @(posedge clk, negedge rst_n) begin
		if (!rst_n)
			timer <= 24'h000000;
		else if (timer_full)
			timer <= 24'h000000;
		else
			timer <= timer + increment;
	end 

    // frequency counter
    always_ff @(posedge clk, negedge rst_n) begin
		if (!rst_n)
			counter <= 16'h0000;
		else if (counter > freq)
			counter <= 16'h0000;
		else
			counter <= counter + increment;
	end 

    assign piezo = (counter > {1'b0, freq[15:1]}) ? 1'b1 : 1'b0;		
	assign piezo_n = ~piezo;    
    

    // State Machine
    typedef enum reg [3:0] {IDLE, NOTE1, NOTE2, NOTE3, NOTE4, NOTE5, NOTE6, NOTE7, NOTE8} state_t;
	state_t state, nxt_state;

    always_ff @(posedge clk, negedge rst_n) 
	begin
		if (!rst_n)
			state <= IDLE;
		else
			state <= nxt_state;
	end

    always_comb begin
	//default//
	nxt_state = state;
    freq = 0;
    duration = 25'h0800000;

	case(state)
	    IDLE: if (go) begin
				nxt_state = NOTE1;
		end 
        NOTE1: begin // D7
            freq = D7_freq_cnt;
            duration = 25'h0800000;
            if (timer_full) begin
                nxt_state = NOTE2;
            end
        end
        NOTE2: begin // E7
            freq = E7_freq_cnt;
            duration = 25'h0800000;
            if (timer_full) begin
                nxt_state = NOTE3;
            end
        end
        NOTE3: begin // F7
            freq = F7_freq_cnt;
            duration = 25'h0800000;
            if (timer_full) begin
                nxt_state = NOTE4;
            end
        end
        NOTE4: begin // E7
            freq = E7_freq_cnt;
            duration = 25'h0800000 + 25'h0400000;
            if (timer_full) begin
                nxt_state = NOTE5;
            end
        end
        NOTE5: begin // F7
            freq = F7_freq_cnt;
            duration = 25'h0400000;
            if (timer_full) begin
                nxt_state = NOTE6;
            end
        end
        NOTE6: begin // D7
            freq = D7_freq_cnt;
            duration = 25'h0800000 + 25'h0400000;
            if (timer_full) begin
                nxt_state = NOTE7;
            end
        end
        NOTE7: begin // A6
            freq = A6_freq_cnt;
            duration = 25'h0400000;
            if (timer_full) begin
                nxt_state = NOTE8;
            end
        end
        NOTE8: begin // D7
            freq = D7_freq_cnt;
            duration = 25'h0800000;
            if (timer_full) begin
                nxt_state = IDLE;
            end
        end

    endcase
    end
 


  
endmodule