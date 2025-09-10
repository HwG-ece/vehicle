module TourLogic(clk,rst_n,x_start,y_start,go,done,indx,move);

  input clk,rst_n;                // 50MHz clock and active low asynch reset
  input [2:0] x_start, y_start;    // starting position on 5x5 board
  input go;                        // initiate calculation of solution
  input [4:0] indx;                // used to specify index of move to read out
  output logic done;            // pulses high for 1 clock when solution complete
  output [7:0] move;            // the move addressed by indx (1 of 24 moves)
  
  typedef enum logic [2:0] {IDLE, INIT, CALC_MOVES, TRY_MOVE, CHECK_DONE, BACKUP} state_t;
  state_t state, nxt_state, last_state;

  // 控制信号
  logic zero, init, update_position, backup;
  
  reg [4:0] board[0:4][0:4];                // keeps track if position visited
  reg [7:0] last_move[0:23];        // last move tried from this spot
  reg [7:0] poss_moves[0:23];        // stores possible moves from this position as 8-bit one hot
  reg [7:0] move_try;                // one hot encoding of move we will try next
  reg [4:0] move_num;                // keeps track of move we are on
  reg [2:0] xx,yy;                    // current x & y position
  reg [2:0] nxt_xx, nxt_yy;         // next x & y position

  // Board Memory结构
  always_ff @(posedge clk) begin
    if (zero)
        board <= '{'{0,0,0,0,0},'{0,0,0,0,0},'{0,0,0,0,0},'{0,0,0,0,0},'{0,0,0,0,0}};
    else if (init)
        board[x_start][y_start] <= 5'h1;    // mark starting position
    else if (update_position)
        board[nxt_xx][nxt_yy] <= move_num + 2;    // mark as visited
    else if (backup)
        board[xx][yy] <= 5'h0;            // mark as unvisited
  end

  // 移动记录和位置更新
  always_ff @(posedge clk) begin
    if (zero) begin
        move_num <= 0;
        xx <= x_start;
        yy <= y_start;
        for (int i = 0; i < 24; i++) begin
            last_move[i] <= 8'h0;
            poss_moves[i] <= 8'h0;
        end
        move_try <= 8'h0;
        nxt_xx <= x_start;
        nxt_yy <= y_start;
    end 
    else if (state == CALC_MOVES) begin
        // 计算当前位置的可能移动
        poss_moves[move_num] <= calc_poss(xx, yy);
        // 选择未尝试过的移动，考虑回溯状态
        move_try <= find_mv(calc_poss(xx, yy), (last_state == BACKUP));
        
        // 计算下一个位置
        if (find_mv(calc_poss(xx, yy), (last_state == BACKUP)) != 8'h0) begin
            nxt_xx <= xx + off_x(find_mv(calc_poss(xx, yy), (last_state == BACKUP)));
            nxt_yy <= yy + off_y(find_mv(calc_poss(xx, yy), (last_state == BACKUP)));
        end
    end
    else if (update_position) begin
        // 记录移动并更新位置
        last_move[move_num] <= move_try;
        move_num <= move_num + 1;
        xx <= nxt_xx;
        yy <= nxt_yy;
    end
    else if (backup) begin
        // 回溯
        last_move[move_num] <= 8'h0;
        move_num <= move_num - 1;
        if (move_num > 0) begin
            xx <= xx - off_x(last_move[move_num-1]);
            yy <= yy - off_y(last_move[move_num-1]);
        end else begin
            xx <= x_start;
            yy <= y_start;
        end
    end
  end

  // 记录上一个状态
  always_ff @(posedge clk, negedge rst_n) begin
    if(!rst_n)
        last_state <= IDLE;
    else
        last_state <= state;
  end

  // 状态机时序逻辑
  always_ff @(posedge clk or negedge rst_n) begin
    if(!rst_n)
        state <= IDLE;
    else
        state <= nxt_state;
  end

  // 状态机组合逻辑
  always_comb begin
    nxt_state = state;
    zero = 0;
    init = 0;
    update_position = 0;
    backup = 0;
    done = 0;
    
    case(state)
        IDLE: begin
            if(go) begin
                nxt_state = INIT;
                zero = 1;
            end
        end
        
        INIT: begin
            init = 1;
            nxt_state = CALC_MOVES;
        end
        
        CALC_MOVES: begin
            nxt_state = TRY_MOVE;
        end
        
        TRY_MOVE: begin
            if(|move_try) begin
                update_position = 1;
                nxt_state = CHECK_DONE;
            end
            else if(move_num == 0) begin
                // 如果是第一步且没有可行移动，直接返回IDLE
                done = 1;
                nxt_state = IDLE;
            end
            else begin
                nxt_state = BACKUP;
            end
        end
        
        CHECK_DONE: begin
            if(move_num == 24) begin
                done = 1;
                nxt_state = IDLE;
            end
            else begin
                nxt_state = CALC_MOVES;
            end
        end
        
        BACKUP: begin
            backup = 1;
            nxt_state = CALC_MOVES;
        end
    endcase
  end

  // 帮助函数，查找下一个可能的移动
  function [7:0] find_mv(input [7:0] poss_mv, input back);
    logic [3:0] last_mv_num;
    logic [7:0] result;
    
    result = 8'h00;
    // 如果是从回溯状态来的，获取上一个移动的编号
    if(back && move_num > 0)
        last_mv_num = get_mv_num(last_move[move_num]);
    else
        last_mv_num = 4'b1111;
        
    // 查找第一个可能的、未尝试过的移动
    for(int i = 0; i < 8; i++) begin
        if(i > last_mv_num[2:0] || !back) begin
            if(poss_mv[i]) begin
                result = 8'h1 << i;
                break;
            end
        end
    end
    
    return result;
  endfunction

  // 帮助函数：获取移动的编号
  function [3:0] get_mv_num(input [7:0] move);
    case(move)
        8'h01: return 0;
        8'h02: return 1;
        8'h04: return 2;
        8'h08: return 3;
        8'h10: return 4;
        8'h20: return 5;
        8'h40: return 6;
        8'h80: return 7;
        default: return 15;
    endcase
  endfunction

    ///////////////////////////////////////////////////
	// Consider writing a function that returns a packed byte of
	// all the possible moves (at least in bound) moves given
	// coordinates of Knight.
	/////////////////////////////////////////////////////
  // 可能移动的计算函数
  /*0  x + 1, y + 2
    1  x - 1, y + 2
    2  x - 2, y + 1
    3  x - 2, y - 1
    4  x - 1, y - 2
    5  x + 1, y - 2
    6  x + 2, y - 1
    7  x + 2, y + 1*/

  function [7:0] calc_poss(input [2:0] xpos,ypos);
    logic [7:0] possible;
    possible = 8'b0;
    
    if(xpos + 1 <  5 && ypos + 2 <   5 && board[xpos + 1][ypos + 2] == 0) possible[0] = 1;
    if(xpos - 1 >= 0 && ypos + 2 <   5 && board[xpos - 1][ypos + 2] == 0) possible[1] = 1;
    if(xpos - 2 >= 0 && ypos + 1 <   5 && board[xpos - 2][ypos + 1] == 0) possible[2] = 1;
    if(xpos - 2 >= 0 && ypos - 1 >=  0 && board[xpos - 2][ypos - 1] == 0) possible[3] = 1;
    if(xpos - 1 >= 0 && ypos - 2 >=  0 && board[xpos - 1][ypos - 2] == 0) possible[4] = 1;
    if(xpos + 1 <  5 && ypos - 2 >=  0 && board[xpos + 1][ypos - 2] == 0) possible[5] = 1;
    if(xpos + 2 <  5 && ypos - 1 >=  0 && board[xpos + 2][ypos - 1] == 0) possible[6] = 1;
    if(xpos + 2 <  5 && ypos + 1 <   5 && board[xpos + 2][ypos + 1] == 0) possible[7] = 1;
    
    return possible;
  endfunction

    ///////////////////////////////////////////////////
	// Consider writing a function that returns a the x-offset
	// the Knight will move given the encoding of the move you
	// are going to try.  Can also be useful when backing up
	// by passing in last move you did try, and subtracting 
	// the resulting offset from xx
	/////////////////////////////////////////////////////
  // X偏移计算函数

  function signed [2:0] off_x(input [7:0] try);
    case(1'b1)
        try[0]: return 3'sd1;
        try[1]: return -3'sd1;
        try[2]: return -3'sd2;
        try[3]: return -3'sd2;
        try[4]: return -3'sd1;
        try[5]: return 3'sd1;
        try[6]: return 3'sd2;
        try[7]: return 3'sd2;
        default: return 3'sd0;
    endcase
  endfunction

    ///////////////////////////////////////////////////
	// Consider writing a function that returns a the y-offset
	// the Knight will move given the encoding of the move you
	// are going to try.  Can also be useful when backing up
	// by passing in last move you did try, and subtracting 
	// the resulting offset from yy
	/////////////////////////////////////////////////////
  // Y偏移计算函数
  
  function signed [2:0] off_y(input [7:0] try);
    case(1'b1)
        try[0]: return 3'sd2;
        try[1]: return 3'sd2;
        try[2]: return 3'sd1;
        try[3]: return -3'sd1;
        try[4]: return -3'sd2;
        try[5]: return -3'sd2;
        try[6]: return -3'sd1;
        try[7]: return 3'sd1;
        default: return 3'sd0;
    endcase
  endfunction

  // 输出移动序列
  assign move = last_move[indx];

endmodule