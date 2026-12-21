`timescale  1ns/1ns
////////////////////////////////////////////////////////////////////////
// Author        : EmbedFire
// Create Date   : 2019/03/20
// Module Name   : tb_tft_char
// Project Name  : tft_char
// Target Devices: Altera EP4CE10F17C8N
// Tool Versions : Quartus 13.0
// Description   : 顶层模块仿真文件
// 
// Revision      : V1.0
// Additional Comments:
// 
// 实验平台: 野火_征途Pro_FPGA开发板
// 公司    : http://www.embedfire.com
// 论坛    : http://www.firebbs.cn
// 淘宝    : https://fire-stm32.taobao.com
////////////////////////////////////////////////////////////////////////

module  tb_tft_char();
tri1 rtc_sda, rtc_scl;
tri1 ctp_sda,ctp_scl,ctp_int;
//********************************************************************//
//****************** Parameter and Internal Signal *******************//
//********************************************************************//
//wire  define
wire            hsync   ;
wire    [15:0]  rgb_tft ;
wire            vsync   ;
wire            tft_clk ;
wire            tft_de  ;
wire            tft_bl  ;

//reg   define
reg             sys_clk     ;
reg             sys_rst_n   ;

//********************************************************************//
//**************************** Clk And Rst ***************************//
//********************************************************************//

//sys_clk,sys_rst_n初始赋值
initial
    begin
        sys_clk     =   1'b1;
        sys_rst_n   <=  1'b0;
        #200
        sys_rst_n   <=  1'b1;
    end

//sys_clk:产生时钟
always  #10 sys_clk = ~sys_clk  ;

// Smoke test using the project's actual PLL model and a pulled-up, empty bus.
integer pixel_clocks, active_pixels,level,high_ticks;
time start_time;
initial begin
    pixel_clocks = 0;
    active_pixels = 0;
    wait (tft_bl === 1'b1);
    @(negedge tft_clk);
    start_time = $time;
    repeat (8925) begin
        @(negedge tft_clk);
        pixel_clocks = pixel_clocks + 1;
        if (tft_de) active_pixels = active_pixels + 1;
    end
    if (active_pixels != 2400 || tft_bl !== 1'b1 ||
        ($time - start_time) < 991600 || ($time - start_time) > 991750)
        $display("FAIL active pixels %d, elapsed %d ns", active_pixels, $time-start_time);
    else
        $display("PASS top PLL lock, backlight, five active lines");
    for(level=1; level<=5; level=level+1) begin
        tft_char_inst.clock_inst.brightness=level;
        wait(tft_char_inst.phase==0);
        high_ticks=0;
        repeat(9000) begin
            @(negedge tft_char_inst.tft_clk_9m);
            if(tft_bl===1'b1) high_ticks=high_ticks+1;
        end
        if(high_ticks!=level*1800) $fatal(1,"PWM %d %d",level,high_ticks);
    end
    $display("PASS 1 kHz backlight PWM, 1800/3600/5400/7200/9000 high cycles");
    $finish;
end
initial begin
    #9000000;
    $display("FAIL timeout after %d clocks",pixel_clocks);
    $finish;
end

//********************************************************************//
//*************************** Instantiation **************************//
//********************************************************************//

//------------- tft_char_inst -------------
tft_char    tft_char_inst
(
    .key_n       (4'b1111   ),
    .ctp_sda(ctp_sda),.ctp_scl(ctp_scl),.ctp_int(ctp_int),.ctp_rst_n(),
    .rtc_scl     (rtc_scl   ),
    .rtc_sda     (rtc_sda   ),
    .sys_clk     (sys_clk   ),   //输入工作时钟,频率50MHz,1bit
    .sys_rst_n   (sys_rst_n ),   //输入复位信号,低电平有效,1bit

    .rgb_tft     (rgb_tft   ),   //输出像素信息,16bit
    .hsync       (hsync     ),   //输出行同步信号,1bit
    .vsync       (vsync     ),   //输出场同步信号,1bit
    .tft_clk     (tft_clk   ),   //输出TFT时钟信号,1bit
    .tft_de      (tft_de    ),   //输出TFT使能信号,1bit
    .tft_bl      (tft_bl    )    //输出背光信号,1bit

);

endmodule
