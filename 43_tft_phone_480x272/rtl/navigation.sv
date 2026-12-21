// Portrait input. Only the game gets an immediate down edge. All other taps
// commit on release; a cancelled contact cannot start an app on the next page.
module navigation(
    input wire clk,rst_n,frame,ms,valid,
    input wire [3:0] contacts,keys,
    input wire [9:0] raw_x,raw_y,
    input wire [1:0] mode,page,
    input wire failed,
    output reg [2:0] app,
    output reg [8:0] offset,
    output wire [2:0] pressed_icon,
    output reg second,
    output reg [3:0] action,
    output reg [3:0] video_keys,
    output reg flap,hold_game,
    output reg toggle_watch,clear_watch
);
localparam [2:0] HOME=0,CLOCK=1,BIRD=2,VIDEO=3,DATE=4,WATCH=5,SETTINGS=6;
wire [8:0] x=raw_y[8:0],y=9'd479-raw_x[8:0];
reg [8:0] sx,sy,drag;
reg down,cancelled,moved;
reg [8:0] silence;
reg [2:0] request;
wire [8:0] dx=x>sx ? x-sx : sx-x;
wire [8:0] dy=y>sy ? y-sy : sy-y;
wire tap=valid && contacts==0 && down && !cancelled && !moved;
wire start=valid && contacts==1 && !down && raw_x<480 && raw_y<272;
wire go_home=keys[3] || (valid && !cancelled && down && sy>=448 &&
    ((contacts==0 && !moved) || (contacts==1 && y+10'd28<sy)));
wire [8:0] target=second ? 9'd272 : 9'd0;
wire [8:0] gap=offset>target ? offset-target : target-offset;
wire [8:0] step=(gap>>2)+9'd5;
wire [1:0] column=sx<92 ? 2'd0 : sx<180 ? 2'd1 : 2'd2;
wire [2:0] icon=second ? 3'd4+column : sx<68 ? CLOCK : sx<136 ? BIRD : sx<204 ? 3'd7 : VIDEO;
assign pressed_icon=app==HOME && down && !moved && !cancelled && sy>=294 && sy<406 ? icon : 3'd0;
wire [3:0] adjust=(sy<208 ? 4'd3 : sy<288 ? 4'd5 : 4'd7)+{3'd0,sx>=186};
wire game_tap=start && y<448;
wire result_row=y>=277 && y<=321;
wire pause_hit=mode==1 && x>=222 && y<52;
wire result_home=mode==3 && result_row && x>=38 && x<=132;
wire result_retry=result_row && x>=140 && x<=234;
reg settings_open;
reg [9:0] repeat_ms;
reg repeated;
wire adjusting=page!=0 && sy>=128 && sy<368 && (sx<86 || sx>=186);
always @(posedge clk or negedge rst_n)
    if(!rst_n) begin repeat_ms<=0; repeated<=0; end
    else if(start) begin repeat_ms<=520; repeated<=0; end
    else if(down && adjusting && ms && !cancelled && !moved && !valid) begin
        if(repeat_ms==0) begin repeat_ms<=124; repeated<=1; end
        else repeat_ms<=repeat_ms-1'b1;
    end
always @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin
        app<=HOME; request<=HOME; offset<=0; second<=0; drag<=0;
        sx<=0; sy<=0; down<=0; cancelled<=0; moved<=0; silence<=0;
        flap<=0; hold_game<=0; action<=0; video_keys<=0; settings_open<=0;
        toggle_watch<=0; clear_watch<=0;
    end else begin
        video_keys<=0; toggle_watch<=0; clear_watch<=0; action<=0;
        if(frame) begin
            app<=request;
            flap<=0; hold_game<=0;
            if(app==HOME && down && !cancelled && sy<448) offset<=drag;
            else if(gap<=step) offset<=target;
            else offset<=offset<target ? offset+step : offset-step;
        end
        if(valid) begin
            silence<=0;
            if(contacts==0) down<=0;
            else if(contacts!=1 || raw_x>=480 || raw_y>=272) begin
                down<=1; cancelled<=1;
            end else if(!down) begin
                sx<=x; sy<=y; down<=1; moved<=0; drag<=target;
                cancelled<=app!=request || (app==HOME && offset!=target);
            end else if(!cancelled) begin
                if(dx>12 || dy>12) moved<=1;
                if(app==HOME && sy<448) begin
                    if(dy>dx && dy>24) cancelled<=1;
                    else if(second) drag<=x>sx ? 9'd272-dx : 9'd272;
                    else drag<=x<sx ? dx : 9'd0;
                end
            end
        end else if(ms && down) begin
            if(silence==350) begin down<=0; cancelled<=1; end
            else silence<=silence+1'b1;
        end
        if(app==SETTINGS && page!=0) settings_open<=1;
        if(app!=SETTINGS && request!=SETTINGS) settings_open<=0;
        if(go_home || (app==SETTINGS && settings_open && page==0)) begin
            request<=HOME; cancelled<=1; flap<=0; hold_game<=0;
            if(page!=0) action<=9;
            if(app==HOME) second<=0;
        end else if(app==request) begin
            if(page!=0) begin
                if(adjusting && down && !cancelled && !moved && !valid && ms && repeat_ms==0)
                    action<=adjust;
                if(tap && !repeated) begin
                    if(sy>=376 && sy<440) action<=sx<136 ? 4'd9 : 4'd10;
                    else if(adjusting) action<=adjust;
                end
            end else case(app)
                HOME: begin
                    if(valid && contacts==0 && down && !cancelled && sy<448) begin
                        if(moved) second<=second ? drag>224 : drag>=48;
                        else if(sy>=294 && sy<406) begin
                            request<=icon;
                            if(icon==SETTINGS && !(|keys[1:0])) action<=3;
                        end else if(sy>=408 && sy<448) second<=sx>=136;
                        else if(sy<104) request<=CLOCK;
                        else if(sy<142) request<=DATE;
                    end
                    if(keys[0]) request<=BIRD;
                    if(keys[1]) request<=VIDEO;
                    if(keys[2]) second<=~second;
                end
                CLOCK,DATE: if(tap && sy>=306 && sy<414) action<=app==CLOCK ? 4'd2 : 4'd1;
                BIRD: begin
                    if(keys[0] || (game_tap && !pause_hit && (mode!=3 || result_retry))) flap<=1;
                    if(keys[1] || (game_tap && (pause_hit || result_home))) hold_game<=1;
                end
                VIDEO: begin
                    video_keys<={1'b0,keys[2:0]};
                    // Physical right margin becomes the top in portrait.
                    if(tap) begin
                        if(failed) video_keys<=4'b0100;
                        else if(sy<60 && sx>=206) video_keys<=4'b1000;
                        else video_keys<=sy<60 ? 4'b0010 : 4'b0001;
                    end
                end
                WATCH: if(tap && sy>=306 && sy<414) begin
                    if(sx<136) clear_watch<=1; else toggle_watch<=1;
                end
                default: ;
            endcase
        end
    end
end
endmodule

module stopwatch(input wire clk,rst_n,ms,toggle_watch,clear_watch,
    output reg running,output reg [23:0] elapsed);
reg [3:0] ms_in_centisecond;
integer k;
reg carry;
reg [23:0] next_time;
always @* begin
    carry=1; next_time=elapsed;
    for(k=0;k<6;k=k+1)
        if(carry) begin
            carry=elapsed[k*4+:4]==(k==3 ? 5 : 9);
            next_time[k*4+:4]=carry ? 4'd0 : elapsed[k*4+:4]+1'b1;
        end
end
always @(posedge clk or negedge rst_n)
    if(!rst_n) begin elapsed<=0; running<=0; ms_in_centisecond<=0; end
    else if(clear_watch) begin elapsed<=0; running<=0; ms_in_centisecond<=0; end
    else begin
        if(toggle_watch) running<=!running;
        if(ms && running) begin
            if(ms_in_centisecond==9) begin ms_in_centisecond<=0; elapsed<=next_time; end
            else ms_in_centisecond<=ms_in_centisecond+1'b1;
        end
    end
endmodule

