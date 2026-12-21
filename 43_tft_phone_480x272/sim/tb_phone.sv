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
// Model the physical flash independently of the reader's byte counter.
reg [7:0] epcs [0:22527];
reg [31:0] cmd;
integer count_bits=0;
reg din=1;
initial begin
    $readmemh("clock.mem",epcs);
    force dut.movie.restore.miso=din;
end
always @(negedge dut.movie.restore.selected) count_bits=0;
always @(posedge dut.movie.restore.sclk) if(dut.movie.restore.selected) begin
    if(count_bits<32) cmd={cmd[30:0],dut.movie.restore.mosi};
    count_bits++;
    if(count_bits==32 && cmd!==32'h03100000) $fatal(1,"command %h",cmd);
end
always @(negedge dut.movie.restore.sclk)
    if(count_bits>=32 && count_bits<180256)
        din=epcs[(count_bits-32)/8][7-count_bits%8];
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
    wait(dut.image_ready);
    if(!dut.restore_loaded) $fatal(1,"flash read");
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
    tap(102,344); @(posedge vsync); repeat(6) @(negedge tft_clk);
    if(!dut.launch || dut.launcher.tank || dut.app!==2) $fatal(1,"bird launch");
    tap(136,466); @(posedge vsync);repeat(6) @(negedge tft_clk);
    tap(170,344); @(posedge vsync); repeat(6) @(negedge tft_clk);
    if(!dut.launch || !dut.launcher.tank || dut.app!==7) $fatal(1,"tank launch");
    $display("PASS touched both launcher icons");
    tap(136,466); @(posedge vsync);repeat(6) @(negedge tft_clk);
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
    // Let the decoder overwrite part of the shared RAM before sleeping.
    force dut.movie.screen.pixel_byte=1;force dut.movie.screen.data=8'hff;
    repeat(64) begin
        @(negedge sys_clk);force dut.movie.screen.pixel_byte=1;
        @(negedge sys_clk);force dut.movie.screen.pixel_byte=0;
        repeat(4) @(negedge sys_clk);
    end
    release dut.movie.screen.pixel_byte;release dut.movie.screen.data;
    force dut.ms=1;repeat(30001) @(negedge tft_clk);release dut.ms;
    wait(dut.standby);wait(dut.image_ready);
    if(dut.app!==0 || !dut.restore_loaded) $fatal(1,"video timeout");
    capture("restored");
    tap(136,344);wait(dut.awake);repeat(5) @(negedge tft_clk);
    if(dut.app!==0 || dut.offset!==0) $fatal(1,"wake home");
    tap(226,330);wait(dut.video_on);
    sys_rst_n=0; #500 sys_rst_n=1; wait(tft_bl);
    if(!dut.standby || dut.app!==0) $fatal(1,"soft reset");
    wait(dut.image_ready);
    if(!dut.restore_loaded || dut.video_on) $fatal(1,"restore after RESET");
    capture("reset");
    $display("PASS video timeout, restored clock, second wake and physical RESET input");
    $finish;
end
initial #1600000000 $fatal(1,"timeout");
endmodule
