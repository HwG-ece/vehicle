module TourCmd(clk,rst_n,start_tour,move,mv_indx,
               cmd_UART,cmd,cmd_rdy_UART,cmd_rdy,
			   clr_cmd_rdy,send_resp,resp);

  input clk,rst_n;			// 50MHz clock and asynch active low reset
  input start_tour;			// from done signal from TourLogic
  input [7:0] move;			// encoded 1-hot move to perform
  output reg [4:0] mv_indx;	// "address" to access next move
  input [15:0] cmd_UART;	// cmd from UART_wrapper
  input cmd_rdy_UART;		// cmd_rdy from UART_wrapper
  output [15:0] cmd;		// multiplexed cmd to cmd_proc
  output cmd_rdy;			// cmd_rdy signal to cmd_proc
  input clr_cmd_rdy;		// from cmd_proc (goes to UART_wrapper too)
  input send_resp;			// lets us know cmd_proc is done with the move command
  output [7:0] resp;		// either 0xA5 (done) or 0x5A (in progress)
  
  logic cntr_zero; //to clear mv_indx
  logic cntr_add; //to increase mv_indx
  logic cntr_done; //to indicate mv_indx is max
  logic mv_Y; //move in y direction
  logic mv_X; //move in x direction
  logic [15:0] cmd_mv; //cmd after decompose move
  logic cmd_sel; //used to select in cmd mux
  logic cmd_rdy_sm; //cmd_rdy from SM
  logic in_keepx;





//mv_indx cntr
  always_ff @(posedge clk)begin
   if(!rst_n)begin
      mv_indx <= 5'b0;
   end
   else if(cntr_zero)begin
      mv_indx <= 5'b0;
   end
   else if(cntr_add)begin
      mv_indx <= mv_indx + 1;
   end
  end

  assign cntr_done = (mv_indx < 5'd23)? 0 : 1;



//decompose move
//for cmd, 16'hABCD, A indicates opcode, BC indicates direciton, D indicates numbers of square
//for move, at which bit is 1, it indicates which type
  always_comb begin
     if(mv_Y)begin
        case(move)
           8'b00000001 : cmd_mv = 16'h4002; //indicates type[0]
           8'b00000010 : cmd_mv = 16'h4002;
           8'b00000100 : cmd_mv = 16'h4001;
           8'b00001000 : cmd_mv = 16'h47F1;
           8'b00010000 : cmd_mv = 16'h47F2;
           8'b00100000 : cmd_mv = 16'h47F2;
           8'b01000000 : cmd_mv = 16'h47F1;
           8'b10000000 : cmd_mv = 16'h4001;
         endcase
      end

     if(mv_X)begin
        case(move)
           8'b00000001 : cmd_mv = 16'h5BF1; //indicates type[0]
           8'b00000010 : cmd_mv = 16'h53F1;
           8'b00000100 : cmd_mv = 16'h53F2;
           8'b00001000 : cmd_mv = 16'h53F2;
           8'b00010000 : cmd_mv = 16'h53F1;
           8'b00100000 : cmd_mv = 16'h5BF1;
           8'b01000000 : cmd_mv = 16'h5BF2;
           8'b10000000 : cmd_mv = 16'h5BF2;
         endcase
      end
   end


// cmd mux
  assign cmd = (cmd_sel)? cmd_mv : cmd_UART;
  assign cmd_rdy = (cmd_sel)? cmd_rdy_sm : cmd_rdy_UART;

//FSM
  typedef enum logic [2:0] {IDLE, MOVEY, KEEPY, MOVEX, KEEPX} state_t;
  state_t state, nxt_state;

  always_ff @(posedge clk, negedge rst_n)begin
    if(!rst_n)begin
       state <= IDLE;
     end
    else begin
       state <= nxt_state;
     end
  end
  
  always_comb begin
   mv_Y = 0;
   mv_X = 0;
   cmd_sel = 0; //in IDLE cmd should be from UART
   cmd_rdy_sm = 0;
   cntr_zero = 0;
   cntr_add = 0;
   in_keepx = 0;
   nxt_state = state;

   case(state)
      IDLE:begin
         if(start_tour)begin
            cntr_zero = 1;
            nxt_state = MOVEY;
         end
      end

      MOVEY:begin
         mv_Y = 1;
         cmd_sel = 1; //cmd should be from tourlogic
         cmd_rdy_sm = 1;
         if(clr_cmd_rdy)begin
            nxt_state = KEEPY;
         end
      end

      KEEPY:begin
         cmd_sel = 1; //keep cmd consistent with MOVEY
         if(send_resp)begin
            nxt_state = MOVEX;
         end
      end

      MOVEX:begin
         mv_X = 1;
         cmd_sel = 1; //cmd should be from tourlogic
         cmd_rdy_sm = 1;
         if(clr_cmd_rdy)begin
            nxt_state = KEEPX;
         end
      end

      KEEPX:begin
         cmd_sel = 1; //keep cmd consistent with MOVEX
//         in_keepx = 1;
         if(send_resp)begin
            if(!cntr_done)begin //back to 2nd state
               nxt_state = MOVEY;
               cntr_add = 1;
            end
            else begin //totally done
               nxt_state = IDLE;
               cmd_sel = 0;
            end
         end
      end


   endcase
  end



//send resp
//  assign resp = ((cntr_done & in_keepx) || !cmd_sel)? 8'hA5 : 8'h5A;
  assign resp = (cntr_done && !cmd_sel)? 8'hA5 : 8'h5A;


endmodule