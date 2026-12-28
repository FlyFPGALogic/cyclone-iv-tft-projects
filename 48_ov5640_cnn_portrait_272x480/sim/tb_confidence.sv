`timescale 1ns/1ps
module tb_confidence;
    reg clk=0, rst_n=0, we=0, start=0;
    always #5 clk=~clk;
    reg [3:0] id;
    reg signed [23:0] score;
    wire ready;
    wire [9:0] pm;
    wire [15:0] bcd;
    digit_confidence dut(clk,rst_n,we,id,score,start,-24'sd500,ready,pm,bcd);
    integer n;
    initial begin
        repeat (3) @(negedge clk);
        rst_n=1;
        for(n=1;n<=10;n=n+1) begin
            we=1;
            for(id=0;id<10;id=id+1) begin
                score=id<n ? -500 : -30000;
                @(negedge clk);
            end
            we=0; start=1; @(negedge clk); start=0;
            wait(ready);
            if (pm!==(1000+n/2)/n || bcd[15:12]*1000+bcd[11:8]*100+bcd[7:4]*10+bcd[3:0]!==pm)
                $fatal(1,"ties %0d, got %d / %h",n,pm,bcd);
            @(negedge clk);
        end
        $display("PASS softmax ties, negative logits and BCD endpoints");
        $finish;
    end
    initial #120000 $fatal(1,"timeout");
endmodule
