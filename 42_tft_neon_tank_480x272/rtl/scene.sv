module scene(
 input wire clk,
 input wire [9:0] pix_x,pix_y,
 input wire [2:0] mode,
 input wire [1:0] wave,hp,difficulty,
 input wire [3:0] kills,alive,shots,
 input wire [3:0][4:0] tx,
 input wire [3:0][3:0] ty,
 input wire [3:0][1:0] dir,
 input wire [3:0][8:0] bx,
 input wire [3:0][7:0] by,
 input wire [15:0] walls,
 input wire [5:0] shield,
 input wire [4:0] fx,
 input wire [3:0] fy,burst,
 output reg [15:0] pix_data
);
`include "arena.svh"
reg [3:0] atlas[0:24575];
reg [3:0] panel[0:65535];
reg [15:0] palette[0:15];
initial begin
    $readmemh("atlas.mem",atlas);
    $readmemh("panel.mem",panel);
    $readmemh("palette.mem",palette);
end
// Same counterclockwise mounting as Flying Bird. The LCD still scans 480x272.
wire [8:0] h=pix_y[8:0];
wire [8:0] x=9'd479-pix_x[8:0],y=h+9'd8;
wire [7:0] col=h[7:0]-8'd8;
wire [7:0] menu_y=x[7:0]-8'd192;
wire [1:0] row=menu_y[6:5];
wire [6:0] label_x=h[6:0]-7'd72;
wire selected=row==difficulty;
wire [3:0] accent=difficulty==0 ? 4'd7 : difficulty==1 ? 4'd13 : 4'd10;
wire [4:0] u=x[8:4];
wire [3:0] v=y[7:4];
wire [3:0] a=x[3:0],b=y[3:0];
wire [4:0] id=crate(u,v);
wire [1:0] page=mode==0 ? 2'd0 : mode[1:0]-1'b1;
wire overlay=mode!=1 && h>=8 && h<264 &&
             (mode==0 ? x>=128 && x<192 : x>=208 && x<272);
wire [7:0] ox=col;
wire [5:0] oy=mode==0 ? x[5:0] : x[5:0]-6'd16;
reg [14:0] addr;
reg [4:0] tile;
reg [3:0] color;
reg use_rom;
integer k;
always @* begin
    k=0; color=1; use_rom=0; tile=0;
    if(u==0 || u==29) begin
        use_rom=h>=8 && h<264;
        if(u==0 && col>=48 && col<96 && a>=3 && a<=12) begin
            use_rom=0;
            color=col[3:0]<2 ? 4'd1 :
                (col<64 ? hp>=1 : col<80 ? hp>=2 : hp>=3) ? 4'd7 : 4'd3;
        end
    end else if(h<24 || h>=248) begin
        color=(h==20 || h==251) ? 4'd9 : 4'd0;
        if((h<15 || h>=257) && x[5:0]<10) color=8;
    end else begin
        color=(a==0 || b==0) ? 4'd2 : 4'd1;
        if((a==0 && b<2)||(b==0 && a<2)) color=3;
        if((x==16 || x==463 || y==32 || y==255)) color=4;
        if(steel(u,v)) begin tile=8; use_rom=1; end
        if(id[4] && walls[id[3:0]]) begin tile=9; use_rom=1; end
        for(k=0;k<4;k=k+1)
            if(alive[k] && u==tx[k] && v==ty[k]) begin
                tile={2'b0,k!=0,dir[k]}; use_rom=1;
                if(k==0 && shield[2] && (a==0 || b==0 || a==15 || b==15)) begin
                    use_rom=0; color=7;
                end
            end
        if(burst!=0 && fx==u && fy==v) begin
            tile=burst>5 ? 5'd20 : 5'd21; use_rom=1;
        end
        for(k=0;k<4;k=k+1)
            if(shots[k] && (x+9'd2-bx[k])<9'd5 && (y+9'd2-{1'b0,by[k]})<9'd5) begin
                use_rom=0; color=k==0 ? 4'd7 : 4'd10;
                if((x+9'd1-bx[k])<9'd3 && (y+9'd1-{1'b0,by[k]})<9'd3) color=6;
            end
    end
    addr={2'b10,tile,a,b};
    if(u==0 || u==29) begin
        addr={2'b00,u==29,a,col};
        if(u==0 && (col[7:4]==9 || col[7:4]==14))
            addr={2'b10,5'd10+(col[7:4]==9 ? {2'b0,wave} : kills),a,col[3:0]};
        if(u==29 && col<56)
            addr={2'b01,difficulty,a,col[6:0]};
    end
    if(mode==0 && x>=192 && x<320 && h>=40 && h<232) begin
        use_rom=0; color=0;
        if(h==40 || h==231 || x==319) color=9;
        if(h>=52 && h<220 && menu_y[4:0]>=3 && menu_y[4:0]<=28) begin
            color=1;
            if(row!=3 && selected && (h<58 || h>=214 || menu_y[4:0]==3 || menu_y[4:0]==28))
                color=accent;
            if(h>=72 && h<200 && menu_y[4:0]>=8 && menu_y[4:0]<24) begin
                use_rom=1;
                addr={2'b01,row,menu_y[3:0]-4'd8,label_x};
            end
        end
    end
end
reg [3:0] art,card,flat;
reg show_card,show_art;
reg [15:0] rgb;
always @(posedge clk) begin
    art<=atlas[addr]; card<=panel[{page,oy,ox}];
    flat<=color; show_card<=overlay; show_art<=use_rom;
    rgb<=palette[show_card ? card : show_art ? art : flat];
    pix_data<=rgb;
end
endmodule
