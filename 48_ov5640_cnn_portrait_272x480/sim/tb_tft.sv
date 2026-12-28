`timescale 1ns/1ps
module tb_tft;
    reg clk=0, rst_n=0;
    always #5 clk=~clk;
    wire req, de, hs, vs, lcd_clk, bl;
    reg [15:0] source;
    wire [15:0] rgb;
    tft_ctrl dut(clk,rst_n,source,req,rgb,hs,vs,lcd_clk,de,bl);
    reg [7:0] pixels[0:7839];
    integer frame_no=0, x=0, y=0, ix, iy, level, fd;
    reg [7:0] thin_input[0:783];
    integer u,v;
    reg thin;
    integer writes=0, runs=0;
    initial begin
        $readmemh("../sim/digits.hex",pixels);
        thin=$test$plusargs("THIN");
        $readmemh("../sim/thin.hex",thin_input);
        if(thin) fd=$fopen("../.cache/thin.hex","w");
        else fd=$fopen("../.cache/tft.hex","w");
        repeat(4) @(negedge clk);
        rst_n=1;
    end
    // Model the FIFO's registered read. Count by requests, independent
    // of TFT internals. Draw a shifted dark 7 on slightly shaded paper.
    always @(posedge clk) if(req) begin
        ix=(x-180)/4; iy=(y-76)/4;
        level=242-(x/24)-(y/32);
        if(thin && x>=184 && x<296 && y>=80 && y<192) begin
            u=x-184; v=y-80;
            level=210-u/3+v/6;
            if(frame_no<6 && ((u<=87 && v>=16 && v<18) ||
                (v>=16 && v<94 && 2*u+v>=188 && 2*u+v<=192)))
                level=level-58;
        end else if(!thin && frame_no<6 && x>=180 && x<292 && y>=76 && y<188)
            level=level-(pixels[7*784+iy*28+ix]*3/4);
        source<={level[7:3],level[7:2],level[7:3]};
        if(x==479) begin
            x<=0;
            if(y==271) begin y<=0; frame_no<=frame_no+1; end
            else y<=y+1;
        end else x<=x+1;
    end
    integer pos=0;
    always @(negedge clk) begin
        if (dut.overlay.roi.state==4)
            $display("check edge=%d bounds=%d %d %d %d ink=%d",dut.overlay.roi.edge_ink,
                     dut.overlay.roi.xmin,dut.overlay.roi.xmax,dut.overlay.roi.ymin,dut.overlay.roi.ymax,dut.overlay.roi.ink);
        if (dut.overlay.we) begin
            if (dut.overlay.addr!==writes || dut.overlay.busy) $fatal(1,"bad input sequence");
            if (thin && dut.overlay.pixel!==thin_input[writes])
                $fatal(1,"thin input mismatch %d %d %d",writes,dut.overlay.pixel,thin_input[writes]);
            writes=writes+1;
        end
        if (dut.overlay.start) begin
            if (writes!=784) $fatal(1,"missing pixels");
            writes=0;
        end
        if(dut.overlay.done) begin
            $display("prediction %d margin %d",dut.overlay.digit,dut.overlay.margin);
            if(dut.overlay.digit!==7) $fatal(1,"expected 7");
            runs=runs+1;
        end
        if (de) begin
            if ((^rgb)===1'bx) $fatal(1,"unknown color");
            if (pos>=5*480*272 && pos<6*480*272) begin
                if(pos>5*480*272 && dut.overlay.shown!==7) $fatal(1,"unstable display");
                if(pos>5*480*272 && (dut.overlay.shown_pm<990 || !dut.overlay.has_input))
                    $fatal(1,"missing confidence or input");
                $fdisplay(fd,"%04x",rgb);
            end
            if (pos==7*480*272+100) begin
                if (dut.overlay.shown!==10 || dut.overlay.has_input!==0 || dut.overlay.shown_pm!==0 || runs!=3)
                    $fatal(1,"did not clear on blank");
                $fclose(fd);
                $display("PASS 7, stable result and blank paper. Thin mode=%b",thin);
                $finish;
            end
            pos=pos+1;
        end
    end
    initial #13000000 $fatal(1,"timeout");
endmodule




