// Command opcodes
localparam OP_CALABRATE = 4'b0010;
localparam OP_MOVE = 4'b0100;
localparam OP_MOVE_FANFARE = 4'b0101;
localparam OP_TOUR = 4'b0110;
localparam NORTH = 8'h00;
localparam EAST = 8'hbf;
localparam SOUTH = 8'h7f;
localparam WEST = 8'h3f;

// Initialize 
task automatic Initialize(ref testPassed, ref clk, ref RST_n, ref [15:0] cmd, ref send_cmd);
	// Initialize signals
	testPassed = 1;
	clk = 0;
	RST_n = 1;
	cmd = 16'h0000;
	send_cmd = 0;
	// Apply reset
	@(negedge clk);
	RST_n = 0;
	@(posedge clk);
	RST_n =1;
endtask

// Initialize the physics model to the center of the board
task automatic InitializeKnight(ref clk, ref RST_n, ref signed [15:0] omega_lft, ref signed [15:0] omega_rght, ref signed [19:0] heading_robot, ref logic [14:0] xx, ref logic [14:0] yy, ref lftIR_n, ref cntrIR_n, ref rghtIR_n);
	// Apply reset
	@(negedge clk);
	RST_n = 0;
	@(posedge clk);
	RST_n =1;
	omega_lft = 16'h0000;
	omega_rght = 16'h0000;
	heading_robot = 20'h00000;
	xx = 15'h2800;
	yy = 15'h2800;
	lftIR_n = 1;
	cntrIR_n = 1;
	rghtIR_n = 1;
endtask

// Calibrate the knight
task automatic Calibrate(ref clk, ref send_cmd, ref reg [15:0] cmd);
	@(posedge clk);
	send_cmd = 1;
    cmd = {OP_CALABRATE, 12'h000};
	@(posedge clk);
	send_cmd = 0;
endtask

// Move commands
task automatic Move(input [7:0] heading, input [3:0] squares, ref clk, ref reg [15:0] cmd, ref send_cmd);
	@(posedge clk);
	cmd = {OP_MOVE, heading, squares};
	send_cmd = 1;
	@(posedge clk);
	send_cmd = 0;
endtask

task automatic MoveFanfare(input [7:0] heading, input [3:0] squares, ref clk, ref reg [15:0] cmd, ref send_cmd);
	@(posedge clk);
	cmd = {OP_MOVE_FANFARE, heading, squares};
	send_cmd = 1;
	@(posedge clk);
	send_cmd = 0;
endtask

// Tour command
task automatic TourCenter(ref clk, ref reg [15:0] cmd, ref send_cmd);
	repeat(2)@(posedge clk);
	//cmd = {OP_TOUR, 4'bxxxx, 4'b0010, 4'b0010};
	cmd = {OP_TOUR, 4'bxxxx, 4'b0000, 4'b0000};
	send_cmd = 1;
	@(posedge clk);
	send_cmd = 0;
endtask

task automatic TourBottomLeft(ref clk, ref reg [15:0] cmd, ref send_cmd, ref logic [14:0] knightXX, ref logic [14:0] knightYY);
	knightXX = 15'h0800;
	knightYY = 15'h0800;
	repeat(2)@(posedge clk);
	cmd = {OP_TOUR, 4'bxxxx, 4'b0000, 4'b0000};
	send_cmd = 1;
	@(posedge clk);
	send_cmd = 0;
endtask