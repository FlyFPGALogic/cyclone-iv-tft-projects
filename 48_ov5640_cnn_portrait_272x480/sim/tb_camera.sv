`timescale 1ns/1ps
module tb_camera;
    reg clk=0, rst_n=1, pclk=0, href=0, vs=0;
    always #5 clk=~clk;
    always #3 pclk=~pclk;
    reg [7:0] data;
    wire valid, done, scl;
    wire [15:0] rgb;
    tri1 sda;
    reg ack=0;
    assign sda=ack ? 1'b0 : 1'bz;
    ov5640_top dut(clk,rst_n,done,pclk,href,vs,data,done,scl,sda,valid,rgb);

    // Sensor model: decode the wire transaction and ACK each byte.
    integer n=0, i, j;
    reg [31:0] word_in;
    initial forever begin
        @(negedge sda);
        if(scl===1 && rst_n) begin
            @(negedge scl);
            for(i=0;i<4;i=i+1) begin
                for(j=0;j<8;j=j+1) begin
                    @(posedge scl);
                    word_in={word_in[30:0],sda};
                    @(negedge scl);
                end
                #1 ack=1;
                @(negedge scl);
                #1 ack=0;
            end
            if(n>=251 || word_in!=={8'h78,dut.ov5640_cfg_inst.cfg_data_reg[n]})
                $fatal(1,"bad write %d %h",n,word_in);
            n=n+1;
            @(posedge scl);
            @(posedge sda);
        end
    end
    initial begin
        #2 rst_n=0; #70 rst_n=1;
        wait(done);
        repeat(500) @(negedge pclk);
        if(n!=251) $fatal(1,"wrong count %d",n);
        repeat(12) begin
            vs=1; repeat(3) @(negedge pclk);
            vs=0; repeat(3) @(negedge pclk);
        end
        href=1; data=8'hf8; @(negedge pclk);
        data=8'h00; @(negedge pclk);
        if(!valid || rgb!==16'hf800) $fatal(1,"DVP red");
        data=8'h07; @(negedge pclk);
        if(valid) $fatal(1,"extra pixel");
        data=8'he0; @(negedge pclk);
        if(!valid || rgb!==16'h07e0) $fatal(1,"DVP green");
        href=0; repeat(3) @(negedge pclk);
        if(valid) $fatal(1,"stale pixel");
        $display("PASS 251 SCCB writes and DVP RGB565 packing");
        $finish;
    end
    initial #30000000 $fatal(1,"configuration timeout %d",n);
endmodule
