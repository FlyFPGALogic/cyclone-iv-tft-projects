`timescale 1ns/1ps
module tb_screen;
reg clk=0,rst_n=0;
always #5 clk=~clk;
wire [9:0] pix_x,pix_y;
wire [15:0] pix_data,rgb_tft;
wire hsync,vsync,tft_de,tft_bl,tft_clk;
reg [1:0] mode;
reg [9:0] age;
scene dut(.score(12'h016),.best(mode==0 ? 12'h000 : 12'h016),.scroll(8'd20),
    .bird_y(9'd214),.trail1(9'd217),.trail2(9'd220),.trail3(9'd224),.trail4(9'd228),
    .gate_a(11'sd189),.gate_b(11'sd9),.mid_a(9'd170),.mid_b(9'd238),
    .half_a(7'd57),.half_b(7'd57),.flash(5'd0),.level(2'd2),.record_set(mode==3),.*);
tft_ctrl lcd(.tft_clk_9m(clk),.sys_rst_n(rst_n),.*);
integer f,i,n;
task automatic capture(input [1:0] state,input string name);
    mode=state; age=state==0 ? 4 : 7;
    f=$fopen({name,".rgb565"},"wb");
    if(!f) $fatal(1,"open");
    n=0;
    for(i=0;i<525*286;i++) begin
        @(negedge clk);
        if(tft_de) begin
            if(^rgb_tft===1'bx) $fatal(1,"unknown output at %d",n);
            if(n==0 && mode==1 && rgb_tft!==16'h0865) $fatal(1,"floor alignment");
            if(n==479 && mode==1 && rgb_tft!==16'h0865) $fatal(1,"header alignment");
            $fwrite(f,"%c%c",rgb_tft[15:8],rgb_tft[7:0]);
            n++;
        end else if(rgb_tft!==0) $fatal(1,"blanking");
    end
    if(n!=480*272) $fatal(1,"pixel count");
    $fclose(f);
    $display("PASS %s frame %d active pixels",name,n);
endtask
initial begin
    repeat(3) @(negedge clk); rst_n=1;
    capture(0,"title");
    capture(1,"play");
    capture(2,"pause");
    capture(3,"lost");
    $finish;
end
endmodule
