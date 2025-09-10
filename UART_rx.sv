module UART_rx(
       input clk, 
       input rst_n, 
       input RX, 
       input clr_rdy, 
       output reg [7:0] rx_data, 
       output reg rdy
);

       reg [8:0] rx_shft_reg;
       reg [11:0] baud_cnt;
       reg [3:0] bit_cnt;
       logic shift, set_rdy, start, receiving, rx_1, rx_2;


  typedef enum reg[1:0] {IDLE, REC} state_t;
  state_t state, nxt_state;

  //Shift assign
  assign shift = (baud_cnt == 0) ? 1 : 0; 

  assign rx_data = rx_shft_reg[7:0];



  //Double flop for meta stability
  always_ff @(posedge clk) begin 
	  rx_1 <= RX;
	  rx_2 <= rx_1;
  end



  //Baud counter
  always_ff @(posedge clk) begin 
       if (start || shift) 
	   baud_cnt <= (start) ? 1302 : 2604;//baud_cnt is half for first sample
       else if (receiving)
	   baud_cnt <= baud_cnt - 1;
  end


  //Bit counter
  always_ff @(posedge clk) begin 
       if (start)
	   bit_cnt <= 0;
       else if (shift)
	   bit_cnt <= bit_cnt + 1;

  end



  //Shift register
  always_ff @(posedge clk) begin
       if (shift) 
	   rx_shft_reg <= {rx_2, rx_shft_reg[8:1]};

  end


  //State flop 
  always_ff @(posedge clk or negedge rst_n) begin 
        if (!rst_n)
	    state <= IDLE;
      else
	    state <= nxt_state;
  end



  //Next state logic
  always_comb begin

  receiving = 0;
  set_rdy = 0; 
  start = 0;

  nxt_state = state;

  case (state) 
	IDLE: begin
		if (!rx_2) begin
	            set_rdy = 0; 
		    start = 1;
                    nxt_state = REC;
		end
	      end


	REC: begin
                if (bit_cnt < 4'b1010) begin
                    receiving = 1;
                    start = 0;
                end
		else if (bit_cnt == 4'b1010) begin
                    set_rdy = 1;
                    receiving = 0;
		    nxt_state = IDLE;  
		end
	     end
endcase
end


  //Output logic
  always_ff @(posedge clk or negedge rst_n) begin 
       
       if (!rst_n)
	   rdy <= 1'b0;
       else if (clr_rdy == 1)
           rdy <= 1'b0;
       else if (start)
	   rdy <= 1'b0;
       else if (set_rdy)
	   rdy <= 1'b1;

  end


endmodule
