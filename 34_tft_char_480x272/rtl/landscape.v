// Indexed landscape. Two ROMs share an address and use 30 M9K blocks.
module landscape(input wire clk, input wire [15:0] addr, output reg [15:0] rgb);
reg [3:0] lo [0:40799];
reg [1:0] hi [0:40799];
initial begin
    $readmemb("sky_lo.mem",lo);
    $readmemb("sky_hi.mem",hi);
end
reg [5:0] index;
always @(posedge clk) index <= {hi[addr],lo[addr]};
always @* begin
    case (index)
        6'd0: rgb=16'h1128;
        6'd1: rgb=16'h1149;
        6'd2: rgb=16'h118a;
        6'd3: rgb=16'h19ab;
        6'd4: rgb=16'h19ec;
        6'd5: rgb=16'h1a0d;
        6'd6: rgb=16'h224e;
        6'd7: rgb=16'h226f;
        6'd8: rgb=16'h22b0;
        6'd9: rgb=16'h2af0;
        6'd10: rgb=16'h3331;
        6'd11: rgb=16'h3b72;
        6'd12: rgb=16'h43b3;
        6'd13: rgb=16'h4bf3;
        6'd14: rgb=16'h5434;
        6'd15: rgb=16'h5c75;
        6'd16: rgb=16'h64b5;
        6'd17: rgb=16'h7cf5;
        6'd18: rgb=16'h9514;
        6'd19: rgb=16'had54;
        6'd20: rgb=16'hc573;
        6'd21: rgb=16'hdd93;
        6'd22: rgb=16'hf5d2;
        6'd23: rgb=16'hf612;
        6'd24: rgb=16'hfe32;
        6'd25: rgb=16'hfe73;
        6'd26: rgb=16'hfeb3;
        6'd27: rgb=16'hfef3;
        6'd28: rgb=16'hffb8;
        6'd29: rgb=16'hff55;
        6'd30: rgb=16'hff17;
        6'd31: rgb=16'hbebb;
        6'd32: rgb=16'hc471;
        6'd33: rgb=16'hac12;
        6'd34: rgb=16'h9413;
        6'd35: rgb=16'h7bb3;
        6'd36: rgb=16'h5331;
        6'd37: rgb=16'h5b71;
        6'd38: rgb=16'h6c13;
        6'd39: rgb=16'h84b4;
        6'd40: rgb=16'hfe75;
        6'd41: rgb=16'he532;
        6'd42: rgb=16'hbc72;
        6'd43: rgb=16'h93f2;
        6'd44: rgb=16'h2a4d;
        6'd45: rgb=16'h32af;
        6'd46: rgb=16'h4330;
        6'd47: rgb=16'h53b2;
        6'd48: rgb=16'h08e6;
        6'd49: rgb=16'h1148;
        6'd50: rgb=16'h11ca;
        6'd51: rgb=16'h224d;
        6'd52: rgb=16'h4b71;
        6'd53: rgb=16'h53f2;
        6'd54: rgb=16'h7494;
        6'd55: rgb=16'h9d55;
        6'd56: rgb=16'hcd73;
        6'd57: rgb=16'hedd3;
        6'd58: rgb=16'hfe73;
        6'd59: rgb=16'hff76;
        6'd60: rgb=16'h08a4;
        6'd61: rgb=16'h0906;
        6'd62: rgb=16'h1189;
        6'd63: rgb=16'h328e;
    endcase
end
endmodule
