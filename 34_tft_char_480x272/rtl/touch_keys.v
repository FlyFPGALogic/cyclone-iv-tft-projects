// Each contact owns the button where it began. Sliding off cancels.
// Action codes: 1 date, 2 time, 3..8 minus/plus by row, 9 cancel, 10 save.
module touch_keys(
    input wire clk,rst_n,ms,
    input wire event_valid,
    input wire [3:0] contacts,
    input wire [9:0] raw_x,raw_y,
    input wire [1:0] page,
    output reg [3:0] action, held
);
wire [9:0] x = raw_y;
wire [9:0] y = 10'd479 - raw_x;
reg [3:0] target;
always @* begin
    target=0;
    if (x<272 && y<480) begin
        if (page==0) begin
            if (y<150) target=11;
            if (y>=150 && y<330) target=1;
            if (y>=335 && y<436) target=2;
        end else if (y>=394 && y<470) begin
            if (x>=8 && x<132) target=9;
            if (x>=140 && x<264) target=10;
        end else if (x<86 || x>=186) begin
            if (y>=139 && y<215) target=(x<86) ? 4'd3 : 4'd4;
            if (y>=222 && y<298) target=(x<86) ? 4'd5 : 4'd6;
            if (y>=305 && y<381) target=(x<86) ? 4'd7 : 4'd8;
        end
    end
end
// Home gestures defer clicks until release. One swipe consumes one contact.
reg down, home, consumed, moved;
reg [9:0] sx,sy;
wire [9:0] dx=x>sx ? x-sx : sx-x;
wire [9:0] dy=y>sy ? y-sy : sy-y;
wire travel=dx>14 || dy>14;
reg [9:0] repeat_ms;
reg [8:0] silence;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        home<=0; consumed<=0; moved<=0; sx<=0; sy<=0;
        held<=0; action<=0; down<=0; repeat_ms<=0; silence<=0;
    end else begin
        action<=0;
        if (ms && repeat_ms!=0) repeat_ms<=repeat_ms-1'b1;
        if (event_valid) begin
            silence<=0;
            if (contacts==0) begin
                // Save and cancel only on deliberate release.
                if (down && !consumed && (!home ? held>=9 : !moved)) action<=held;
                down<=0; held<=0;
            end else if (contacts!=1) begin
                down<=1; held<=0; consumed<=1;
            end else if (!down) begin
                down<=1; held<=target; repeat_ms<=page==0 ? 750 : 520;
                sx<=x; sy<=y; home<=page==0; consumed<=0; moved<=0;
                if (page!=0 && target<9) action<=target;
            end else if (consumed) held<=0;
            else if (home) begin
                if(travel) moved<=1;
                if(dx>=42 && dx>dy+12) begin
                    action<=x<sx ? 4'd12 : 4'd13;
                    consumed<=1; held<=0;
                end else if(dy>=42 && dy>dx+12) begin
                    action<=y<sy ? 4'd14 : 4'd15;
                    consumed<=1; held<=0;
                end else if(!travel && !moved && repeat_ms==0) begin
                    action<=3; consumed<=1; held<=0;
                end
            end else if (held!=target) held<=0;
            else if (held>=3 && held<=8 && repeat_ms==0) begin
                action<=held; repeat_ms<=125;
            end
        end else if (ms && down) begin
            // Recover from a lost release without committing a value.
            if (silence==350) begin down<=0; held<=0; end
            else silence<=silence+1'b1;
        end
    end
end
endmodule
