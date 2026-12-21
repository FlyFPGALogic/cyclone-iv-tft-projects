// Cell coordinates in screen space. Rows x=1..28 and columns y=2..15.
function automatic steel(input [4:0] x,input [3:0] y);
reg [4:0] u;
begin
    u=x<=14 ? x : 5'd29-x;
    steel=(u==5 && ((y>=4 && y<=6)||(y>=11 && y<=13))) ||
          ((u>=8 && u<=10) && (y==5 || y==12)) ||
          ((u==12 || u==13) && (y==8 || y==9)) ||
          ((u==2 || u==3) && (y==8 || y==9));
end
endfunction
// Bit 4 indicates a destructible cell, low four bits select its state.
function automatic [4:0] crate(input [4:0] x,input [3:0] y);
reg [4:0] u;
begin
    u=x<=14 ? x : 5'd29-x;
    crate=0;
    if(u==8 && y>=8 && y<=9) crate={1'b1,x>14,2'd0,y[0]};
    if(u==13 && (y==4 || y==13)) crate={1'b1,x>14,2'd1,y[0]};
    if(u==6 && (y==6 || y==11)) crate={1'b1,x>14,2'd2,y[0]};
    if(u==11 && (y==5 || y==12)) crate={1'b1,x>14,2'd3,y[0]};
end
endfunction
