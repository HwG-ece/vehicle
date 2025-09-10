module MtrDrv(lft_spd, rght_spd, lftPWM1, lftPWM2, rghtPWM1, rghtPWM2, clk, rst_n);

input signed [10:0]lft_spd;
input signed [10:0]rght_spd;
input clk, rst_n;
output lftPWM1, lftPWM2, rghtPWM1, rghtPWM2;

logic [10:0]duty1, duty2;

assign duty1 = lft_spd + 11'h400;
assign duty2 = rght_spd + 11'h400;

PWM11 P1(.duty(duty1), .PWM_sig(lftPWM1), .PWM_sig_n(lftPWM2), .clk(clk), .rst_n(rst_n));
PWM11 P2(.duty(duty2), .PWM_sig(rghtPWM1), .PWM_sig_n(rghtPWM2), .clk(clk), .rst_n(rst_n));

endmodule


