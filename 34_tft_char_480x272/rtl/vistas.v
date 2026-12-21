// Two alternative banners generated from geometry. No full-frame storage.
module vistas(input wire clk,input wire [9:0] x,y,input wire [1:0] mode,output reg [15:0] rgb);
wire [8:0] cx=mode==1 ? 9'd76 : 9'd193;
wire [8:0] dx=x>cx ? x-cx : cx-x;
wire [8:0] dy=y>52 ? y-52 : 52-y;
wire [17:0] r2=dx*dx+dy*dy;
wire [7:0] hash=(x[7:0]*8'd71) ^ (y[7:0]*8'd157);
wire [5:0] blockid=x[9:4];
wire [5:0] roof=(blockid*6'd27) ^ (blockid*6'd7);
wire [9:0] tower=x>115 ? x-115 : 115-x;
wire [7:0] coast=8'd103-{3'd0,roof[5:1]};
reg [15:0] c;
reg [20:0] dunes;
always @* case(x[8:2])
    7'd0: dunes={7'd76,7'd83,7'd126};
    7'd1: dunes={7'd79,7'd84,7'd126};
    7'd2: dunes={7'd81,7'd84,7'd126};
    7'd3: dunes={7'd83,7'd85,7'd125};
    7'd4: dunes={7'd85,7'd86,7'd125};
    7'd5: dunes={7'd86,7'd88,7'd124};
    7'd6: dunes={7'd87,7'd89,7'd124};
    7'd7: dunes={7'd87,7'd90,7'd123};
    7'd8: dunes={7'd87,7'd91,7'd122};
    7'd9: dunes={7'd87,7'd92,7'd121};
    7'd10: dunes={7'd86,7'd94,7'd120};
    7'd11: dunes={7'd85,7'd95,7'd119};
    7'd12: dunes={7'd84,7'd96,7'd118};
    7'd13: dunes={7'd83,7'd97,7'd117};
    7'd14: dunes={7'd82,7'd98,7'd116};
    7'd15: dunes={7'd81,7'd100,7'd115};
    7'd16: dunes={7'd81,7'd101,7'd114};
    7'd17: dunes={7'd81,7'd101,7'd113};
    7'd18: dunes={7'd81,7'd102,7'd112};
    7'd19: dunes={7'd81,7'd103,7'd111};
    7'd20: dunes={7'd81,7'd104,7'd110};
    7'd21: dunes={7'd81,7'd104,7'd110};
    7'd22: dunes={7'd81,7'd105,7'd109};
    7'd23: dunes={7'd81,7'd105,7'd109};
    7'd24: dunes={7'd80,7'd105,7'd108};
    7'd25: dunes={7'd79,7'd105,7'd108};
    7'd26: dunes={7'd78,7'd105,7'd108};
    7'd27: dunes={7'd76,7'd105,7'd108};
    7'd28: dunes={7'd74,7'd104,7'd108};
    7'd29: dunes={7'd72,7'd104,7'd109};
    7'd30: dunes={7'd70,7'd103,7'd109};
    7'd31: dunes={7'd68,7'd102,7'd109};
    7'd32: dunes={7'd66,7'd101,7'd110};
    7'd33: dunes={7'd64,7'd101,7'd111};
    7'd34: dunes={7'd63,7'd99,7'd112};
    7'd35: dunes={7'd62,7'd98,7'd113};
    7'd36: dunes={7'd62,7'd97,7'd114};
    7'd37: dunes={7'd62,7'd96,7'd115};
    7'd38: dunes={7'd63,7'd95,7'd116};
    7'd39: dunes={7'd65,7'd94,7'd117};
    7'd40: dunes={7'd67,7'd92,7'd118};
    7'd41: dunes={7'd68,7'd91,7'd119};
    7'd42: dunes={7'd70,7'd90,7'd120};
    7'd43: dunes={7'd72,7'd89,7'd121};
    7'd44: dunes={7'd74,7'd87,7'd122};
    7'd45: dunes={7'd76,7'd86,7'd123};
    7'd46: dunes={7'd77,7'd85,7'd124};
    7'd47: dunes={7'd78,7'd84,7'd124};
    7'd48: dunes={7'd79,7'd84,7'd125};
    7'd49: dunes={7'd79,7'd83,7'd125};
    7'd50: dunes={7'd79,7'd82,7'd126};
    7'd51: dunes={7'd79,7'd82,7'd126};
    7'd52: dunes={7'd79,7'd81,7'd126};
    7'd53: dunes={7'd79,7'd81,7'd126};
    7'd54: dunes={7'd79,7'd81,7'd126};
    7'd55: dunes={7'd80,7'd81,7'd126};
    7'd56: dunes={7'd80,7'd81,7'd125};
    7'd57: dunes={7'd81,7'd81,7'd125};
    7'd58: dunes={7'd82,7'd82,7'd124};
    7'd59: dunes={7'd84,7'd82,7'd123};
    7'd60: dunes={7'd85,7'd83,7'd122};
    7'd61: dunes={7'd86,7'd84,7'd122};
    7'd62: dunes={7'd87,7'd85,7'd121};
    7'd63: dunes={7'd88,7'd86,7'd120};
    7'd64: dunes={7'd88,7'd87,7'd119};
    7'd65: dunes={7'd88,7'd88,7'd117};
    7'd66: dunes={7'd87,7'd89,7'd116};
    7'd67: dunes={7'd86,7'd90,7'd115};
    default: dunes=0;
endcase
wire [7:0] ridge1={1'b0,dunes[20:14]};
wire [7:0] ridge2={1'b0,dunes[13:7]};
wire [7:0] ridge3={1'b0,dunes[6:0]};
wire [6:0] haze = y[6:0]+{5'b0,hash[1:0]};
wire [4:0] dusk_g=5'd7+haze[6:2];
wire [4:0] dusk_r=5'd16+haze[6:3];
wire [4:0] night_b=5'd9+haze[6:3];
always @* begin
    if(mode==1) begin
        // Moonlit waterfront
        c={haze[6:4],2'b00,1'b0,haze[6:2],night_b};
        if(hash==17 && x[1]!=y[2]) c=16'hd6ff;
        if(r2<400) c=16'hffda;
        if(y>=coast-14 && y<108) c=16'h416f;
        if(y>=coast && y<108) begin
            c=16'h1928;
            if(x[1:0]==1 && y[1:0]==1 && hash[6]) c=16'hfdaf;
        end
        if(y<108 && ((tower<7 && y>54) || (tower<4 && y>44) || (tower==0 && y>26)))
            c=(y==55 || y==46 || (tower==0 && y==27)) ? 16'hfead : 16'h1045;
        if(y>=108) begin
            c=y<124 ? 16'h29ad : 16'h10c7;
            if(y[1:0]==1 && hash[6:5]==2) c=16'h5272;
            if(dx<6+{5'd0,y[3:0]} && y[1:0]==0 && hash[7]) c=16'hfed5;
        end
    end else begin
        // Sunset over layered dunes
        c={dusk_r+5'd4,dusk_g,1'b0,5'd17};
        if(r2<676) c=16'hfff6;
        if(y>=ridge1) c=16'hfbae;
        if(y>=ridge2) c=16'hc24b;
        if(y>=ridge3) c=16'h61aa;
        if(y>=134) c=16'h30e7;
        if((x==53 && y>=85) || (x>=49 && x<=57 && y>=95 && y<99) ||
           (x==49 && y>=90 && y<97) || (x==57 && y>=92 && y<97)) c=16'h30e7;
    end
    if(y>=146) c=16'h08a4;
end
always @(posedge clk) rgb<=c;
endmodule
