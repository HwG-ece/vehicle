module cmd_proc(clk,rst_n,cmd,cmd_rdy,clr_cmd_rdy,send_resp,strt_cal,
                cal_done,heading,heading_rdy,lftIR,cntrIR,rghtIR,error,
				frwrd,moving,tour_go,fanfare_go);
				
  parameter FAST_SIM = 1;		// speeds up incrementing of frwrd register for faster simulation
				
  input clk,rst_n;					// 50MHz clock and asynch active low reset
  input [15:0] cmd;					// command from BLE
  input cmd_rdy;					// command ready
  output logic clr_cmd_rdy;			// mark command as consumed
  output logic send_resp;			// command finished, send_response via UART_wrapper/BT
  output logic strt_cal;			// initiate calibration of gyro
  input cal_done;					// calibration of gyro done
  input signed [11:0] heading;		// heading from gyro
  input heading_rdy;				// pulses high 1 clk for valid heading reading
  input lftIR;						// nudge error +
  input cntrIR;						// center IR reading (have I passed a line)
  input rghtIR;						// nudge error -
  output reg signed [11:0] error;	// error to PID (heading - desired_heading)
  output reg [9:0] frwrd;			// forward speed register
  output logic moving;				// asserted when moving (allows yaw integration)
  output logic tour_go;				// pulse to initiate TourCmd block
  output logic fanfare_go;			// kick off the "Charge!" fanfare on piezo



//frwrd register
  logic [9:0] dec_frwrd_cal, inc_frwrd_cal;
  logic signed [9:0] frwrd_cal;
  logic inc_frwrd, dec_frwrd, clr_frwrd, zero, max_spd;

  assign zero = ~(|frwrd); //zero should be 0 when frwrd is 0
  assign max_spd = &frwrd[9:8]; //when frwrd is 11xx is max speed

  assign inc_frwrd_cal = (FAST_SIM)? 10'h020 : 10'h003;
  assign dec_frwrd_cal = (FAST_SIM)? 10'h040 : 10'h006; //dec_frwrd_cal should be twice of inc_frwrd_cal
  assign frwrd_cal = (inc_frwrd)? inc_frwrd_cal : -dec_frwrd_cal;

  always_ff @(posedge clk)begin
    if(clr_frwrd)begin
      frwrd <= 10'h0;
    end
    else if(heading_rdy & (inc_frwrd|dec_frwrd) & ~(inc_frwrd&max_spd) & ~(dec_frwrd&zero))begin //heading is rdy and speed is inside the constraint range and should be changed
      frwrd <= frwrd + frwrd_cal;
    end
  end


//counting squares  
  logic move_cmd, move_done, prev_cntrIR, edge_cmd;
  logic [2:0] num_squr_cmd;
  logic [3:0] num_squr_cmd_cnt, line_cnt;

  always_ff @(posedge clk)begin
    if(move_cmd)begin
      num_squr_cmd <= cmd[2:0];
    end
  end

  assign num_squr_cmd_cnt = {num_squr_cmd , 1'b0}; //double the number of squares to count lines

  always_ff @(posedge clk, negedge rst_n)begin //get previous state of cntrIR
    if(!rst_n)begin
      prev_cntrIR <= 0;
    end
    else begin
      prev_cntrIR <= cntrIR;
    end
  end

  always_ff @(posedge clk, negedge rst_n)begin
    if(!rst_n)begin
      edge_cmd <= 0;
    end
    else if(~prev_cntrIR & cntrIR)begin //when previous state is low and next is hign, it is a positive edge
      edge_cmd <= 1;
    end
    else begin
      edge_cmd <= 0;
    end
  end

  always_ff @(posedge clk)begin
    if(move_cmd)begin
      line_cnt <= 0;
    end
    else if(edge_cmd)begin
      line_cnt <= line_cnt + 1;
    end
  end

  assign move_done = (num_squr_cmd_cnt === line_cnt)? 1'b1 : 1'b0; //when 2x squre equals to center line , moving is done


//PID interface
  logic signed [11:0] lftIR_nudge, rhgtIR_nudge, err_nudge;
  logic signed [11:0] desired_heading;


  always_ff @(posedge clk)begin //expand 8-bit cmd into 12-bit desired_heading
    if(move_cmd)begin
      desired_heading <= (cmd[11:4] === 8'h00)? 12'h000 : {cmd[11:4], 4'hF};
    end
  end

  assign lftIR_nudge = (FAST_SIM)? 12'h1FF : 12'h05F;
  assign rhgtIR_nudge = (FAST_SIM)? 12'hE00 : 12'hFA1;
  assign err_nudge = (lftIR)? lftIR_nudge : ((rghtIR)? rhgtIR_nudge : 12'h000); //get err_nudge

  assign error = heading - desired_heading + err_nudge; //calculate error term

//SM
  logic err_rdy, fanfare;

  typedef enum logic [2:0] {IDLE, OPCODE, TOUR, CALIBRATE, HEADING, SPEED, MAX, DEC} state_t;
  state_t state, nxt_state;

  always_ff @(posedge clk, negedge rst_n)begin  //infer state flop
    if(!rst_n)begin
      state <= IDLE;
    end
    else begin
      state <= nxt_state;
    end
  end

  always_comb begin
    strt_cal = 0;
    clr_cmd_rdy = 0;
    tour_go = 0;
    send_resp = 0;
    move_cmd = 0;
    moving = 0;
    inc_frwrd = 0;
    fanfare = 0;
    clr_frwrd = 0;
    dec_frwrd = 0;
    nxt_state = state;

    case(state)
    IDLE:begin
      clr_frwrd = 1;
      if(cmd_rdy)begin
        clr_cmd_rdy = 1;
        nxt_state = OPCODE;  //change state according to opcode
      end
    end

      OPCODE:begin
        if(cmd[15:12] === 4'b0010)begin
          strt_cal = 1;
          nxt_state = CALIBRATE;
        end
        else if(cmd[15:12] === 4'b0110)begin
          nxt_state = TOUR;
        end
        else if(cmd[15:13] === 3'b010)begin //cmd[12] only decides fanfare
          move_cmd = 1; //start adjusting heading direction
          nxt_state = HEADING;
        end
      end

      CALIBRATE:begin
        if(cal_done)begin
          send_resp = 1;
          nxt_state = IDLE;
        end
      end

      TOUR:begin
        tour_go = 1;
        nxt_state = IDLE;
      end

      HEADING:begin
        moving = 1;
        if(err_rdy)begin
          nxt_state = SPEED;
        end
      end

      SPEED:begin
        inc_frwrd = 1;  //start ramping up speed
        moving = 1;
        if(max_spd)begin
          nxt_state = MAX;
        end
      end

      MAX:begin
        moving = 1; //maintain max speed
        if(move_done)begin
          fanfare = 1;
          nxt_state = DEC;
        end
      end

      DEC:begin
        dec_frwrd = 1; //start ramping down speed
        moving = 1;
        if(zero)begin
          send_resp = 1;
          nxt_state = IDLE;
        end
      end

    endcase
  end

//define err_rdy
  assign err_rdy = ((error <= $signed(12'h02C)) & (error >= $signed(12'hFD4)))? 1'b1 : 1'b0;

//fanfare_go ff
  always_ff @(posedge clk, negedge rst_n)begin
    if(!rst_n)begin
      fanfare_go <= 0;
    end
    else if(move_done)begin
      fanfare_go <= fanfare & cmd[12];
    end
  end





endmodule



  