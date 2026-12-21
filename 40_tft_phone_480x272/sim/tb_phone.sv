 `timescale 1ns/1ps
module clk_gen(input wire areset,inclk0,output logic c0=0,output wire locked);
    assign locked=!areset;
    always #55.556 c0=~c0;
endmodule

module tb_phone;
reg sys_clk=0,sys_rst_n=0;
always #10 sys_clk=~sys_clk;
reg [3:0] key_n=15;
wire sd_clk,sd_mosi,sd_cs_n,ctp_scl,ctp_rst_n,rtc_scl;
tri1 ctp_sda,ctp_int,rtc_sda;
wire hsync,vsync,tft_clk,tft_de,tft_bl;
wire [15:0] rgb_tft;
phone dut(.sd_miso(1'b1),.*);
integer f,n;
task automatic capture(input string name);
    @(posedge vsync);
    f=$fopen({name,".rgb565"},"wb");
    if(!f) $fatal(1,"open");
    n=0;
    repeat(525*286) begin
        @(negedge tft_clk);
        if(tft_de) begin
            if(^rgb_tft===1'bx) $fatal(1,"unknown RGB at %d in %s",n,name);
            $fwrite(f,"%c%c",rgb_tft[15:8],rgb_tft[7:0]); n++;
        end else if(rgb_tft!==0) $fatal(1,"blanking");
    end
    if(n!=480*272) $fatal(1,"pixel count");
    $fclose(f);
    $display("PASS %s frame %d active pixels",name,n);
endtask
reg v=0;
reg [9:0] rx,ry;
reg [3:0] count;
task automatic report(input integer x,y,fingers);
    @(negedge tft_clk); rx=479-y; ry=x; count=fingers; v=1;
    @(negedge tft_clk); v=0;
    repeat(4) @(negedge tft_clk);
endtask
task automatic tap(input integer x,y);
    report(x,y,1); report(x,y,0);
endtask
initial begin
    #200 sys_rst_n=1;
    wait(tft_bl);
    force dut.hms=24'h145017; force dut.rtc_ok=1; force dut.date_ok=1;
    force dut.valid=v; force dut.raw_x=rx; force dut.raw_y=ry; force dut.contacts=count;
    if(dut.standby!==1) $fatal(1,"not in standby at boot");
    report(0,0,0);
    report(50,330,2); report(50,330,0);
    capture("standby");
    if(!dut.standby || dut.app!=0) $fatal(1,"spurious wake");
    report(136,344,1);
    @(posedge vsync);repeat(5) @(negedge tft_clk);
    if(dut.standby || dut.app!=0) $fatal(1,"wake");
    report(136,344,1);report(136,344,0);
    capture("home");
    if(dut.app!=0 || dut.mode!=0 || dut.offset!=0) $fatal(1,"wake leaked");
    $display("PASS standby, ignore multitouch, held wake, release without launch");
    if($test$plusargs("BOOT_ONLY")) $finish;
    tap(136,344); capture("bird");
    if(dut.app!==2 || dut.mode!==0) $fatal(1,"bird launch");
    tap(140,211); capture("flight");
    if(dut.mode!==1) $fatal(1,"game start");
    tap(136,466);
    @(posedge vsync); @(posedge vsync); repeat(5) @(negedge tft_clk);
    if(dut.app!==0 || dut.mode!==2) $fatal(1,"home auto pause");
    report(239,340,1); report(40,340,1); report(40,340,0);
    wait(dut.offset==272);
    capture("tools");
    tap(220,332); capture("settings");
    if(dut.page!==3) $fatal(1,"settings");
    tap(44,329); tap(205,408);
    @(posedge vsync); repeat(5) @(negedge tft_clk);
    if(dut.brightness!=4 || dut.app!=0) $fatal(1,"settings save");
    tap(136,342); capture("watch");
    if(dut.app!=5) $fatal(1,"stopwatch");
    tap(136,465); @(posedge vsync);repeat(5) @(negedge tft_clk);
    tap(136,466); wait(dut.offset==0);
    tap(226,330); @(posedge vsync);repeat(5) @(negedge tft_clk);
    if(!dut.video_on || dut.standby) $fatal(1,"movie after boot");
    sys_rst_n=0; #500 sys_rst_n=1; wait(tft_bl);
    if(dut.standby || dut.app!==0) $fatal(1,"soft reset");
    $display("PASS player entry and reset without recycling boot data");
    $finish;
end
initial #1300000000 $fatal(1,"timeout");
endmodule
