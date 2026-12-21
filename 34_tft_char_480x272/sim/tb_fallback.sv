`timescale 1ns/1ns
module tb_fallback;
    reg clk = 0, rst_n = 0;
    tri1 scl, sda;
    wire [23:0] hms;
    wire rtc_ok;
    always #5 clk = ~clk;
    wall_clock dut(.clk(clk), .rst_n(rst_n), .key_n(4'b1111),
                   .event_valid(1'b0),.contacts(4'd0),.raw_x(10'd0),.raw_y(10'd0),
                   .theme(),.scenery(),.brightness(),.level_hint(),.page(),.pending_value(),.held(),
                   .host_set(1'b0), .host_ymd(24'd0),
                   .ymd(), .field(), .weekday(), .date_ok(),
                   .scl(scl), .sda(sda), .hms(hms), .editing(), .rtc_ok(rtc_ok));
    initial begin
        repeat(5) @(negedge clk);
        rst_n=1;
        repeat(8999999) @(negedge clk);
        if (rtc_ok !== 0 || hms !== 0) $fatal(1,"Early tick");
        @(negedge clk);
        if (hms !== 1) $fatal(1,"Missing tick");
        $display("PASS no RTC, first second exactly 9000000 pixel clocks");
        $finish;
    end
endmodule

