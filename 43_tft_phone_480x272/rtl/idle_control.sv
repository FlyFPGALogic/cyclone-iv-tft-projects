module idle_control(
    input wire clk,rst_n,ms,frame,valid,wake_touch,streaming,
    input wire [3:0] contacts,keys,
    output reg awake,swallow
);
    reg [14:0] idle_ms;
    reg wake_pending,held;
    wire activity=(valid && (contacts!=0 || held)) || |keys || streaming;
    always @(posedge clk or negedge rst_n)
        if(!rst_n) begin
            awake<=0; idle_ms<=0; wake_pending<=0; swallow<=0; held<=0;
        end else begin
            if(valid) begin
                held<=contacts!=0;
                if(contacts==0) swallow<=0;
                else if(!awake) swallow<=1;
            end
            if(!awake) begin
                idle_ms<=0;
                if(wake_touch || keys[3]) wake_pending<=1;
                if(frame && wake_pending) begin awake<=1; wake_pending<=0; end
            end else if(activity || held) idle_ms<=0;
            else if(idle_ms==30000) begin
                if(frame) awake<=0;
            end else if(ms) idle_ms<=idle_ms+1'b1;
        end
endmodule
