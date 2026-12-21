`timescale 1ns/1ps
module tb_video;
    logic clk=0, reset_n=0, miso=1;
    logic [3:0] keys=0;
    wire sclk,cs,mosi,hs,vs,pclk,de,bl;
    wire [15:0] rgb;
    wire [9:0] px,py;
    wire [15:0] pix;
    wire failed,locked;
    clk_gen pll(!reset_n,clk,pclk,locked);
    player dut(clk,reset_n,pclk,locked,px,py,keys,miso,sclk,mosi,cs,pix,1'b0,15'd0,2'd0,,,failed,,,);
    tft_ctrl lcd(pclk,reset_n,pix,px,py,rgb,hs,vs,,de,bl);
    always #10 clk=~clk;
    reg [7:0] bytes [0:49151];
    reg [7:0] encoded [0:13311];
    integer fd,ret;
    logic missing=1;
    bit byte_addressing;
    initial byte_addressing=$test$plusargs("BYTE_MODE");
    initial begin
        fd=$fopen("../../../35_tft_video_480x272/sdcard/VIDEO.BIN","rb");
        if(!fd) $fatal(1,"missing VIDEO.BIN");
        ret=$fseek(fd,512+1530*24576,0);
        ret=$fread(bytes,fd);
        if(ret!=49152) $fatal(1,"short file");
        $fclose(fd);
        fd=$fopen("../../../35_tft_video_480x272/board/VIDEO.BIN","rb");
        ret=$fseek(fd,4054528,0); // TFT2 packets for the same two frames
        ret=$fread(encoded,fd);
        if(ret!=13312 || encoded[0]!=13 || encoded[6656]!=13) $fatal(1,"bad compact fixture");
        $fclose(fd);
        #200 reset_n=1;
        #300000000 $fatal(1,"timeout");
    end
    // Partition starts at 8. Root chain 2 -> 3. File chain 5 -> 7 -> 9 ...
    localparam [87:0] NAME="NIB   OEDIV";
    function automatic [7:0] sector(input integer a,i);
        integer c,j,k;
        begin
            sector=0;
            // Alternate model: no MBR, addresses 0..511 alias the boot record.
            if(byte_addressing) begin
                a=a>>9;
                if(a!=1) a=a+8;
            end
            if(byte_addressing && a==1) begin
                case(i)
                    0,1: sector="R";
                    2: sector="a";
                    3,486: sector="A";
                    484,485: sector="r";
                    487: sector="a";
                    default: ;
                endcase
            end else if(a==0 || a==8) begin
                if(i==510) sector='h55;
                if(i==511) sector='haa;
                if(a==0 && i==454) sector=8;
                if(a==8) case(i)
                    12: sector=2; 13: sector=8; 14: sector=32; 16: sector=1;
                    34: sector=16; 37: sector=4; 44: sector=2;
                    default: ;
                endcase
            end else if(a==40) begin
                if(i%4==0) sector=i==8 ? 3 : i/4+2;
            end else if(a>=1064 && a<1072) begin
                if(i%32==0) sector='he5;
            end else if(a==1072 && missing) begin
                sector=0;
            end else if(a==1072) begin
                if(i==0) sector='he5;
                if(i>=32 && i<43) sector=NAME[(i-32)*8 +: 8];
                if(i==43) sector='h20;
                if(i==58) sector=5;
                if(i==61) sector=byte_addressing ? 8'h36 : 8'hc2;
            end else begin
                c=(a-1064)/8+2;
                if(c<5 || !(c%2)) $fatal(1,"bad cluster %0d",c);
                j=(c-5)/2*8+(a-1064)%8;
                k=(j-1)*512+i;
                if(j==0) case(i)
                    0: sector="T"; 1: sector="F"; 2: sector="T"; 3: sector=byte_addressing ? "2" : "1";
                    4: sector=2;
                    11: sector=8'h36;
                    default: ;
                endcase
                else if(byte_addressing && k<13312) sector=encoded[k];
                else if(!byte_addressing && k<49152) sector=bytes[k]; else $fatal(1,"beyond EOF");
            end
        end
    endfunction
    task automatic send_byte(input logic [7:0] value);
        integer n;
        for(n=7;n>=0;n=n-1) begin
            @(negedge sclk); miso=value[n]; @(posedge sclk);
        end
    endtask
    logic [47:0] request;
    integer i,reads=0,tries=0;
    initial forever begin
        @(negedge cs);
        repeat(48) begin @(posedge sclk); request={request[46:0],mosi}; end
        send_byte('hff);
        case(request[47:40])
            'h40: send_byte(1);
            'h48: begin send_byte(1);send_byte(0);send_byte(0);send_byte(1);send_byte('haa);end
            'h77: send_byte(1);
            'h69: begin send_byte(tries==0); tries=tries+1;end
            'h7a: begin send_byte(0);send_byte('hc0);send_byte(0);send_byte(0);send_byte(0);end
            'h51: begin
                reads=reads+1; send_byte(0); repeat(4) send_byte('hff); send_byte('hfe);
                for(i=0;i<512;i=i+1) send_byte(sector(request[39:8],i));
                send_byte('hff);send_byte('hff);
            end
            default: $fatal(1,"bad command %h",request);
        endcase
        @(posedge cs); miso=1;
    end
    always @(posedge clk) if(reset_n && (dut.error || (dut.fault!=0 && dut.fault!=3)))
        $fatal(1,"card %b FAT %d LBA %0d",dut.error,dut.fault,dut.lba);
    integer ppm,bright=0;
    logic capture=0,retried=0;
    initial begin
        wait(dut.fault==3);
        @(posedge vs);
        ppm=$fopen("missing.ppm","wb");
        $fwrite(ppm,"P6\n480 272\n255\n");
        capture=1;
        @(posedge vs);
        capture=0;
        $fclose(ppm);
        if(bright<1000) $fatal(1,"missing message not displayed");
        $display("PASS missing VIDEO.BIN, rendered text, pressing KEY3");
        missing=0; @(negedge pclk); keys[2]=1;
        @(negedge pclk); keys[2]=0;
        wait(!dut.rst_n); wait(dut.rst_n);
        retried=1;
    end
    integer scans=0, x=0, y=0,frame_idx=0,addr;
    logic [1:0] shade;
    logic [15:0] expected;
    logic last_ack=0;
    integer swaps=0,sx,sy,icons=0,shot;
    wire vertical=scans==1 || scans==2;
    // Issue commands during active scan, never at a frame boundary.
    initial begin
        wait(swaps==1);
        repeat(4) begin
            wait(de && y==130 && x==180);
            @(negedge pclk); keys=(scans==0 || scans==2) ? 4'b1000 : 4'b0001;
            @(negedge pclk); keys=0;
            @(posedge vs);
        end
    end
    always @(negedge pclk) if(!bl) begin
        x=0; y=0;
    end else begin
        if(dut.ack!=last_ack) begin
            if(x!=0 || y!=0) $fatal(1,"mid-screen swap");
            last_ack=dut.ack;
            frame_idx=swaps%2;
            if(swaps && scans!=2*swaps+2) $fatal(1,"cadence error %d",scans);
            swaps=swaps+1;
            $display("swap %d at %.3f ms, sectors=%d",swaps,$realtime/1e6,reads);
        end
        if(de) begin
            if(capture) begin
                $fwrite(ppm,"%c%c%c",{rgb[15:11],3'b0},{rgb[10:5],2'b0},{rgb[4:0],3'b0});
                if(rgb==16'hffff) bright=bright+1;
            end
            if(swaps>0) begin
                expected=0;
                if(x==0 && y==0) begin
                    if(dut.screen.portrait!==vertical) $fatal(1,"rotation scan %d",scans);
                    if(scans<2) shot=$fopen(scans==0 ? "wide.raw" : "tall.raw","wb");
                end
                if(scans<2) $fwrite(shot,"%c%c",rgb[15:8],rgb[7:0]);
                if(vertical ? (x>=138 && x<342) : (x>=60 && x<420 && y>=1 && y<=270)) begin
                    sx=vertical ? ((2*y+1)*360)/544 : x-60;
                    sy=vertical ? ((2*(341-x)+1)*270)/408 : y-1;
                    addr=sy*360+sx;
                    shade=bytes[frame_idx*24576+addr/4][(addr%4)*2 +: 2];
                    case(shade)
                        0: expected=16'h0022; 1: expected=!(sx%2) && !(sy%2) ? 16'hefff : 16'h0022;
                        2: expected=!(sx%2) || sy%2 ? 16'hefff : 16'h0022; 3: expected=16'hefff;
                    endcase
                end else if(x>=428 && x<=471 && y>=214 && y<=257) begin
                    if(^rgb===1'bx) $fatal(1,"button X");
                    if(rgb==16'h27ff) icons++;
                    expected=rgb;
                end else if(dut.screen.paused) begin
                    if(vertical && x>=84 && x<108 && ((y>=128 && y<133)||(y>=139 && y<144))) expected=16'hbdf7;
                    if(!vertical && y>=124 && y<148 && ((x>=23 && x<28)||(x>=33 && x<38))) expected=16'hbdf7;
                end
                if(rgb!==expected) $fatal(1,"(%d,%d) %h != %h",x,y,rgb,expected);
            end
            if(x==479) begin
                x=0;
                if(y==271) begin
                    y=0;
                    if(swaps>0) begin
                        if(dut.streaming!==!dut.screen.paused) $fatal(1,"standby inhibit");
                        if(icons<80) $fatal(1,"missing rotation control");
                        icons=0;
                        if(scans<2) $fclose(shot);
                        scans=scans+1;
                    end
                    if(swaps==3) begin
                        if(!retried) $fatal(1,"retry not tested");
                        if(dut.byte_mode!==byte_addressing) $fatal(1,"bad address mode");

                        $display("PASS address mode byte=%d",byte_addressing);
                        $display("PASS SPI, FAT32, 7 full scans, rotation, pause, frame cadence and EOF loop");
                        $finish;
                    end
                end else y=y+1;
            end else x=x+1;
        end else if(rgb!==0) $fatal(1,"blanking");
    end
endmodule
