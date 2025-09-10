//////////////////////////////////////////////////////
// Interfaces with ST 6-axis inertial sensor.       //
// In this application we only use Z-axis gyro      //
// for heading of the robot. Fusion correction      //
// comes from "guardrail" signals lftIR/rghtIR.     //
//////////////////////////////////////////////////////
module inert_intf (
  input wire clk, rst_n,           // Clock and reset
  input wire MISO,                 // SPI input from inertial sensor
  input wire INT,                  // High when measurement ready
  input wire strt_cal,             // Initiate calibration of yaw readings
  input wire moving,               // Only integrate yaw when moving
  input wire lftIR, rghtIR,        // Guardrail sensors
  output wire cal_done,            // Pulses high for 1 clock when calibration done
  output wire signed [11:0] heading, // Robot heading
  output wire rdy,                 // High for 1 clock when new outputs are ready
  output wire SS_n, SCLK, MOSI     // SPI outputs
);

  parameter FAST_SIM = 1;  // Used to speed up simulation

  ///////////////////////////////////////////////
  // Internal signals and registers declaration //
  ///////////////////////////////////////////////
  logic [15:0] cmd, resp;
  logic snd, done, C_Y_H, C_Y_L;
  logic [7:0] yaw_low, yaw_high;
  logic [15:0] timer;
  logic vld;
  logic [15:0] yaw_rt;
  logic INT_ff1, INT_ff2;

  // Instantiate SPI monarch //
  SPI_mnrch iSPI_M(.clk(clk), .rst_n(rst_n), .SS_n(SS_n), .SCLK(SCLK), .MISO(MISO), .MOSI(MOSI),
                  .cmd(cmd), .done(done), .resp(resp), .snd(snd));
  

  // Instantiate Angle Engine that takes in angular rate readings  //
  // and acceleration info and produces a heading reading         //
  inertial_integrator #(FAST_SIM) iINT(.clk(clk), .rst_n(rst_n), .strt_cal(strt_cal),.vld(vld),
                          .rdy(rdy),.cal_done(cal_done), .yaw_rt(yaw_rt),.moving(moving),.lftIR(lftIR),
                          .rghtIR(rghtIR),.heading(heading));



  // Holding register //
    always_ff @(posedge clk) begin
		if (C_Y_L) begin
            yaw_low = resp[7:0];     // Store Yaw Low byte
        end 
        else if (C_Y_H) begin
            yaw_high = resp[7:0];    // Store Yaw High byte
        end
    end

    assign yaw_rt = {yaw_high, yaw_low};



  // counter //
    always_ff @(posedge clk or negedge rst_n) begin
		if (!rst_n) begin
			timer <= 16'h0000;
		end 
        else begin
			timer <= timer + 16'h0001;
		end
	end


  // Double flop active high interrupt //
    always_ff @(posedge clk) begin
		if (vld) begin
            INT_ff1 <= 0;
            INT_ff2 <= 0;
        end 
        else begin
            INT_ff1 <= INT;
            INT_ff2 <= INT_ff1;
        end
    end

  //////////////////////////////
  // State Machine Definition //
  //////////////////////////////
  typedef enum logic [3:0] {
    INIT1, INIT2, INIT3, WAIT, READ1, READ2, ASRT_VLD
  } state_t;

  state_t state, nxt_state;

  always_ff @(posedge clk, negedge rst_n) begin
    if (!rst_n)
      state <= INIT1;
    else
      state <= nxt_state;
  end

  always_comb begin
    // Default values
    cmd = 16'b0;
    snd = 0;
    C_Y_H = 0;
    C_Y_L = 0;
    vld = 0;
    nxt_state = state;

    case (state)
      INIT1: begin
        cmd = 16'h0D02;
        if (&timer) begin
          nxt_state = INIT2;
          snd = 1;
        end
      end

      INIT2: begin
        cmd = 16'h1160;
        if (done) begin
          nxt_state = INIT3;
          snd = 1;
        end
      end

      INIT3: begin
        cmd = 16'h1440;
        if (done) begin
          nxt_state = WAIT;
          snd = 1;
        end
      end

      WAIT: begin
        cmd = 16'hA600;
        if (INT_ff2) begin
          nxt_state = READ1;
          snd = 1;
        end
      end

      READ1: begin
        cmd = 16'hA700;
        if (done) begin
          nxt_state = READ2;
          snd = 1;
          C_Y_L = 1;
        end
      end

      READ2: begin
        if (done) begin
          nxt_state = ASRT_VLD;
          C_Y_H = 1;
        end
      end

      ASRT_VLD: begin
        vld = 1;
        nxt_state = WAIT;
      end

      default: nxt_state = INIT1;
    endcase
  end



endmodule
