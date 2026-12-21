`timescale 1ns/1ns
module tb_screen;
    reg clk = 0, rst_n = 0;
    reg [23:0] hms = 24'h14_50_17;
    reg [23:0] ymd = 24'h26_12_16;
    reg [1:0] field = 0;
    reg [2:0] weekday = 3;
    reg [1:0] page=0,style=0;
    wire [9:0] x,y;
    wire [15:0] data,rgb;
    wire de;
    always #5 clk = !clk;
    tft_ctrl ctrl(.tft_clk_9m(clk),.sys_rst_n(rst_n),.pix_data(data),
                  .pix_x(x),.pix_y(y),.rgb_tft(rgb),.tft_de(de),
                  .hsync(),.vsync(),.tft_clk(),.tft_bl());
    tft_pic pic(.tft_clk_9m(clk),.sys_rst_n(rst_n),.pix_x(x),.pix_y(y),
                .theme(style),.scenery(style),.brightness(3'd3),.level_hint(1'b0),.page(page),.pending_value(page==1 ? 24'h261216 : 24'h174028),.held(4'd0),
                .hms(hms),.ymd(ymd),.field(field),.weekday(weekday),.date_ok(1'b1),
                .editing(1'b0),.rtc_ok(1'b1),.pix_data(data));
    integer i, n, f;
    task automatic extra_frame(input string name, input [1:0] edit_part);
        integer j, count, fd, gold, mint;
        begin
            fd=$fopen(name,"wb");
            if (!fd) $fatal(1,"Cannot open %s",name);
            hms=24'h08_08_08;
            ymd=24'h26_08_08;
            weekday=6;
            field=edit_part;
            count=0; gold=0; mint=0;
            while (ctrl.cnt_v!=0 || ctrl.cnt_h!=0) @(negedge clk);
            for (j=0;j<525*286;j=j+1) begin
                @(negedge clk);
                if (de) begin
                    if ((^rgb) === 1'bx) $fatal(1,"Unknown color");
                    if (rgb==16'hfe90) gold=gold+1;
                    if (rgb==16'h76fb) mint=mint+1;
                    $fwrite(fd,"%c%c",rgb[15:8],rgb[7:0]);
                    count=count+1;
                end
            end
            $fclose(fd);
            if (count!=130560 || (style==0 && page==0 && gold<600) || (style==0 && edit_part==0 && mint<400))
                $fatal(1,"Bad weekend or settings frame %d %d",gold,mint);
        end
    endtask
    initial begin
        repeat (5) @(negedge clk);
        rst_n=1;
        f=$fopen("frame.rgb565","wb");
        if (!f) $fatal(1,"Cannot open dump");
        n=0;
        for (i=0;i<525*286;i=i+1) begin
            @(negedge clk);
            if (de) begin
                if ((^rgb) === 1'bx) $fatal(1,"Unknown RGB");
                if (pic.time_bcd !== 24'h145017 || pic.date_bcd!==24'h261216) $fatal(1,"Mid-frame update");
                $fwrite(f,"%c%c",rgb[15:8],rgb[7:0]);
                n=n+1;
                if (n==65280) begin hms=24'h145018; ymd=24'h261217; end
            end else if (rgb !== 0) $fatal(1,"Blanking");
        end
        $fclose(f);
        if (n!=480*272) $fatal(1,"Wrong active pixel count");
        repeat (7000) @(negedge clk);
        if (pic.time_bcd !== 24'h145018 || pic.date_bcd!==24'h261217) $fatal(1,"Frame not updated");
        extra_frame("weekend.rgb565",0);
        extra_frame("month_set.rgb565",2);
        page=1; extra_frame("date_menu.rgb565",0);
        page=2; extra_frame("time_menu.rgb565",0);
        page=3; extra_frame("options.rgb565",0);
        page=0; style=1; extra_frame("moon.rgb565",0);
        style=2; extra_frame("sunset.rgb565",0);
        $display("PASS weekend and date adjustment frames");
        $display("PASS 480x272 frame, blanking, coherent snapshot, next frame");
        $finish;
    end
endmodule
