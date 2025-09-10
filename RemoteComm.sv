module RemoteComm(snd_cmd, cmd, clk, rst_n, cmd_snt, resp_rdy, resp, RX, TX);

input clk, rst_n, RX, snd_cmd;
input [15:0]cmd;
output TX;
output logic cmd_snt;
output resp_rdy;
output [7:0]resp;

logic sel_high, trmt, tx_done, set_cmd_snt;
logic [7:0] tx_data, low;

typedef enum logic [1:0] {IDLE, HIGH, LOW} state_t;
state_t state, nxt_state;

//get value of low
always_ff @(posedge clk)begin
    if(snd_cmd)begin
        low[7:0] <= cmd[7:0];
    end
end

//get value of tx_data
assign tx_data[7:0] = (sel_high)? cmd[15:8] : cmd[7:0];

//get value of cmd_snt
always_ff @(posedge clk, negedge rst_n)begin
    if(!rst_n)begin
        cmd_snt <= 0;
    end
    else if(snd_cmd)begin
        cmd_snt <= 0;
    end
    else if(set_cmd_snt)begin
        cmd_snt <= 1;
    end
end

//infer state flop
always_ff @(posedge clk, negedge rst_n)begin
    if(!rst_n)begin
        state <= IDLE;
    end
    else begin
        state <= nxt_state;
    end
end



always_comb begin
    nxt_state = state;
    sel_high = 0;
    set_cmd_snt = 0;
    trmt = 0;

    case(state)
    IDLE:begin
        if(snd_cmd)begin
            trmt = 1;
            sel_high = 1;
            nxt_state = HIGH;
        end
    end

    HIGH:begin
        if(tx_done)begin
            trmt = 1;
            sel_high = 0;
            nxt_state = LOW;
        end
    end

    LOW:begin
        if(tx_done)begin
            set_cmd_snt = 1;
            nxt_state = IDLE;
        end
    end

    default:begin
        nxt_state = IDLE;
    end
    endcase
end

UART iuart(.clk(clk), .rst_n(rst_n), .TX(TX), .RX(RX), .trmt(trmt), .tx_done(tx_done), .tx_data(tx_data), .clr_rx_rdy(resp_rdy), .rx_rdy(resp_rdy), .rx_data(resp)); //TX connected to RX, RX connected to TX

endmodule


