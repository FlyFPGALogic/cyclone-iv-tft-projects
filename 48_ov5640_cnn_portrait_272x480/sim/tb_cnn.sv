`timescale 1ns/1ps
module tb_cnn;
    reg clk=0, rst_n=0, start=0, we=0;
    always #5 clk=~clk;
    reg [9:0] addr;
    reg [7:0] pixel;
    wire busy,done;
    wire [3:0] digit;
    wire [23:0] margin;
    wire [9:0] pm;
    wire [15:0] bcd;
    reg [9:0] percent[0:9];
    digit_cnn dut(clk,rst_n,we,addr,pixel,start,busy,done,digit,margin,pm,bcd);
    reg [7:0] pixels[0:7839];
    reg signed [23:0] expected[0:99];
    integer test_id, i, checks=0, winner, runner;
    initial begin
        $readmemh("../sim/percent.hex",percent);
        $readmemh("../sim/digits.hex",pixels);
        $readmemh("../sim/scores.hex",expected);
        repeat (4) @(negedge clk);
        rst_n=1;
        for(test_id=0;test_id<10;test_id=test_id+1) begin
            for(i=0;i<784;i=i+1) begin
                we=1; addr=i; pixel=pixels[784*test_id+i]; @(negedge clk);
            end
            we=0; start=1; @(negedge clk); start=0;
            wait(done);
            winner=0; runner=-8388608;
            for(i=1;i<10;i=i+1)
                if(expected[10*test_id+i]>expected[10*test_id+winner]) winner=i;
            for(i=0;i<10;i=i+1)
                if(i!=winner && expected[10*test_id+i]>runner) runner=expected[10*test_id+i];
            if(digit!==winner || margin!==($signed(expected[10*test_id+winner])-runner))
                $fatal(1,"rank mismatch %d",test_id);
            if(pm!==percent[test_id] || bcd[15:12]*1000+bcd[11:8]*100+bcd[7:4]*10+bcd[3:0]!==pm)
                $fatal(1,"softmax or BCD mismatch %d %d %h",test_id,pm,bcd);
            $display("confidence in permille %d",pm);
            $display("label %0d prediction %0d margin %0d",test_id,digit,margin);
            @(negedge clk);
        end
        if (checks!=100) $fatal(1,"missing scores");
        $display("PASS 100 scores, 10 rankings and confidences");
        $finish;
    end
    always @(posedge clk)
        if(dut.state==2 && dut.layer==2) begin
            if(dut.sum!==expected[test_id*10+dut.co])
                $fatal(1,"mismatch %d %d %h %h",test_id,dut.co,dut.sum,expected[test_id*10+dut.co]);
            checks=checks+1;
        end
    initial #20000000 $fatal(1,"timeout");
endmodule
