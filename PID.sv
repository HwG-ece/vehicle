module PID(clk, rst_n, moving, err_vld, error, frwrd, lft_spd, rght_spd);

input clk, rst_n, moving, err_vld;
input signed [11:0] error;
input [9:0] frwrd;
output signed [10:0] lft_spd, rght_spd;


//P_term
parameter P_COEFF = 6'h10;

logic signed [9:0]signed_err_sat;
logic signed [13:0] P_term;



assign signed_err_sat = (~error[11] && |error[10:9])? 10'h1FF : (error[11] && ~&error[10:9])? 10'h200 : error[9:0];

assign P_term = signed_err_sat * P_COEFF;


//I_term
logic signed [9:0]err_sat;
assign err_sat = signed_err_sat;

logic signed [8:0]I_term;

logic signed [14:0]n1, n2, n3, nxt_integrator, integrator;
logic m1, m2;


assign n1[14:0] = {{5{err_sat[9]}},err_sat[9:0]}; //extand err_sat into 15 bits

assign n2[14:0] = n1[14:0] + integrator[14:0]; //accumulate module

assign n3[14:0] = (m2)? n2 : integrator; //mux connected with AND gate

assign nxt_integrator[14:0] = (moving)? n3 : 15'h0000; //mux judgement based on 'moving?'

always_ff @(posedge clk, negedge rst_n) //asynchronous ff
  if (!rst_n)
    integrator[14:0] <= 15'h0000;
  else
    integrator[14:0] <= nxt_integrator[14:0];

assign I_term[8:0] = integrator[14:6]; // assign I_term

and A1(m2, err_vld, !m1); 

assign m1 = (n1[14] == integrator[14] && n1[14] !== n2[14])? 1'b1:1'b0; //judgement whether oferflow


//D_term


logic signed [12:0]D_term;

logic signed [9:0]q1, q2, prev_err, D_diff; //d1 & q1 refer to the input & output of ff1, others are the same
logic signed [7:0]D_sat;



localparam signed [4:0]D_COEFF = 5'h07;


//ff1
always_ff @(posedge clk, negedge rst_n)begin
    if(!rst_n)begin
        q1 <= 0;
    end
    else if(err_vld)begin
        q1 <= err_sat;
    end
end




//ff2
always_ff @(posedge clk, negedge rst_n)begin
    if(!rst_n)begin
        q2 <= 0;
    end
    else if(err_vld)begin
        q2 <= q1;
    end
end


//ff3
always_ff @(posedge clk, negedge rst_n)begin
    if(!rst_n)begin
        prev_err <= 0;
    end
    else if(err_vld)begin
        prev_err <= q2;
    end
end

//calculate D_diff
assign D_diff = err_sat - prev_err;


//sat to 8-bit
assign D_sat[7:0] = (~D_diff[9] & |D_diff[8:7])? 8'b01111111 : 
(D_diff[9] & ~&D_diff[8:7])? 8'b10000000 : 
D_diff[7:0];


//signed mutiply
assign D_term = D_sat * D_COEFF;


//PID
logic signed [12:0] p_term;
logic signed [13:0] p_sat;
logic signed [13:0] i_sat;
logic signed [13:0] d_sat;
logic signed [13:0] PID;
logic [10:0] frwrd_ze;
logic signed [10:0] lft_sat, rght_sat;


assign p_term = P_term[13:1]; //divide P_term by 2
assign p_sat = {p_term[12], p_term};
assign i_sat = {{5{I_term[8]}}, I_term};
assign d_sat = {D_term[12], D_term};

assign PID = p_sat + i_sat + d_sat; //get PID by sum

assign frwrd_ze = {1'b0, frwrd};

assign lft_sat = (moving)? frwrd_ze + PID[13:3] : 11'h000;
assign rght_sat = (moving)? frwrd_ze - PID[13:3] : 11'h000;


assign lft_spd = (lft_sat[10] && ~PID[13])? 11'h3FF : lft_sat; //overflow happens when two positive numbers get into a negative number
assign rght_spd = (rght_sat[10] && PID[13])? 11'h3FF : rght_sat; //overflow happens when positive number minus a negative number get into a negative number


endmodule
