`timescale 1ns/1ns
module tb_calendar;
    tri1 scl,sda;
    wall_clock dut(.clk(1'b0),.rst_n(1'b0),.scl(scl),.sda(sda),.key_n(4'hf),
                   .event_valid(1'b0),.contacts(4'd0),.raw_x(10'd0),.raw_y(10'd0),
                   .theme(),.scenery(),.brightness(),.level_hint(),.page(),.pending_value(),.held(),
                   .host_ymd(24'd0),.host_set(1'b0),.ymd(),.field(),.weekday(),
                   .date_ok(),.rtc_ok(),.editing(),.hms());
    function automatic [7:0] bcd(input integer x);
        bcd = (x/10)*16 + (x%10);
    endfunction
    integer y, m, d, n, length;
    reg [23:0] date, expected;
    initial begin
        n=0;
        expected=24'h000101;
        for (y=2000;y<2100;y=y+1) begin
            for (m=1;m<=12;m=m+1) begin
                case(m)
                    2: length = (y%4==0 && (y%100!=0 || y%400==0)) ? 29 : 28;
                    4,6,9,11: length = 30;
                    default: length = 31;
                endcase
                for (d=1;d<=length;d=d+1) begin
                    date = {bcd(y-2000),bcd(m),bcd(d)};
                    if (date!==expected || dut.valid_date(date)!==1 ||
                        dut.day_of_week(date)!==((6+n)%7))
                        $fatal(1,"Bad date %h expected %h index %d",date,expected,n);
                    expected = dut.tomorrow(date);
                    n=n+1;
                end
                if (dut.valid_date({bcd(y-2000),bcd(m),bcd(length+1)})) $fatal(1,"Invalid date");
            end
        end
        if (expected!==24'h000101 || n!=36525) $fatal(1,"Century rollover");
        $display("PASS 36525 dates, weekdays, next date, invalid days, 2000-2099");
        $finish;
    end
endmodule

