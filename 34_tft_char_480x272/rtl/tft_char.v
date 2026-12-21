`timescale  1ns/1ns
////////////////////////////////////////////////////////////////////////
// Author        : EmbedFire
// Create Date   : 2019/03/20
// Module Name   : tft_char
// Project Name  : tft_char
// Target Devices: Altera EP4CE10F17C8N
// Tool Versions : Quartus 13.0
// Description   : 顶层模块
// 
// Revision      : V1.0
// Additional Comments:
// 
// 实验平台: 野火_征途Pro_FPGA开发板
// 公司    : http://www.embedfire.com
// 论坛    : http://www.firebbs.cn
// 淘宝    : https://fire-stm32.taobao.com
////////////////////////////////////////////////////////////////////////

module  tft_char
(
    input   wire            sys_clk     ,   //输入工作时钟,频率50MHz
    input   wire            sys_rst_n   ,   //输入复位信号,低电平有效
    input   wire    [3:0]   key_n       ,   //KEY4 日期，KEY3 确认，KEY2 分，KEY1 时
    output  wire            rtc_scl     ,
    inout   wire            rtc_sda     ,
    output  wire            ctp_scl, ctp_rst_n,
    inout   wire            ctp_sda, ctp_int,

    output  wire    [15:0]  rgb_tft     ,   //输出像素信息
    output  wire            hsync       ,   //输出行同步信号
    output  wire            vsync       ,   //输出场同步信号
    output  wire            tft_clk     ,   //输出TFT时钟信号
    output  wire            tft_de      ,   //输出TFT使能信号
    output  wire            tft_bl          //输出背光信号

);

//********************************************************************//
//****************** Parameter and Internal Signal *******************//
//********************************************************************//

//wire  define
wire            tft_clk_9m  ;   //TFT像素时钟，9 MHz
wire            locked      ;   //PLL locked信号
wire    [9:0]   pix_x, pix_y;
wire    [15:0]  pix_data;
wire    [23:0]  hms;
wire    [23:0]  ymd, host_ymd;
wire    [2:0]   weekday;
wire    [1:0]   field;
wire            date_ok, host_set;
wire            editing, rtc_ok;

// 异步复位，PLL 锁定后在像素时钟域同步释放。
wire reset_ready = sys_rst_n & locked;
reg [1:0] reset_sync;
always @(posedge tft_clk_9m or negedge reset_ready)
    if (!reset_ready) reset_sync <= 2'b00;
    else reset_sync <= {reset_sync[0], 1'b1};
wire rst_n = reset_sync[1];

//********************************************************************//
//*************************** Instantiation **************************//
//********************************************************************//

//------------- clk_gen_inst -------------
clk_gen clk_gen_inst
(
    .areset     (~sys_rst_n ),  //输入复位信号,高电平有效,1bit
    .inclk0     (sys_clk    ),  //输入50MHz晶振时钟,1bit
    .c0         (tft_clk_9m ),  //输出TFT工作时钟,频率9Mhz,1bit

    .locked     (locked     )   //输出pll locked信号,1bit
);

//------------- tft_ctrl_inst -------------
wire bl_enable;
wire [1:0] theme,scenery;
wire [2:0] brightness;
wire level_hint;
reg [13:0] phase;
reg [2:0] duty;
// 9 MHz / 9000 = 1 kHz. Update duty only on the PWM boundary.
always @(posedge tft_clk_9m or negedge rst_n)
    if(!rst_n) begin phase<=0; duty<=5; end
    else if(phase==8999) begin phase<=0; duty<=brightness; end
    else phase<=phase+1'b1;
assign tft_bl=bl_enable && phase < duty*14'd1800;

tft_ctrl    tft_ctrl_inst
(
    .tft_clk_9m  (tft_clk_9m),   //输入时钟,频率9MHz,1bit
    .sys_rst_n   (rst_n     ),   //系统复位,低电平有效,1bit
    .pix_data    (pix_data  ),   //待显示数据,16bit

    .pix_x       (pix_x     ),   //输出TFT有效显示区域像素点X轴坐标,10bit
    .pix_y       (pix_y     ),   //输出TFT有效显示区域像素点Y轴坐标,10bit
    .rgb_tft     (rgb_tft   ),   //输出TFT显示数据,16bit
    .hsync       (hsync     ),   //输出TFT行同步信号,1bit
    .vsync       (vsync     ),   //输出TFT场同步信号,1bit
    .tft_clk     (tft_clk   ),   //输出TFT像素时钟,1bit
    .tft_de      (tft_de    ),   //输出TFT数据使能,1bit
    .tft_bl      (bl_enable)    //输出TFT背光信号,1bit

);

wire [223:0] touch_status;
wire sample_valid;
wire [9:0] raw_x,raw_y;
wire [3:0] contacts, held;
wire [1:0] page;
wire [23:0] pending_value;
wall_clock clock_inst (
    .clk(tft_clk_9m), .rst_n(rst_n), .key_n(key_n),
    .event_valid(sample_valid),.contacts(contacts),.raw_x(raw_x),.raw_y(raw_y),
    .theme(theme),.scenery(scenery),.brightness(brightness),.level_hint(level_hint),
    .page(page),.pending_value(pending_value),.held(held),
    .ymd(ymd), .weekday(weekday), .field(field), .date_ok(date_ok),
    .host_ymd(host_ymd), .host_set(host_set),
    .scl(rtc_scl), .sda(rtc_sda),
    .hms(hms), .editing(editing), .rtc_ok(rtc_ok)
);

touch_panel panel(.clk(tft_clk_9m),.rst_n(rst_n),.scl(ctp_scl),.sda(ctp_sda),
    .reset_n(ctp_rst_n),.irq(ctp_int),.status(touch_status),
    .event_valid(sample_valid),.raw_x(raw_x),.raw_y(raw_y),.count(contacts));

clock_link link_inst (
    .touch_status({touch_status[223:200],page,touch_status[197:0]}),
    .clk(tft_clk_9m), .rst_n(rst_n),
    .status({8'hC7,rtc_ok,date_ok,editing,field,weekday,ymd,hms}),
    .host_ymd(host_ymd), .host_set(host_set)
);

//------------- tft_pic_inst -------------

tft_pic tft_pic_inst
(
    .theme(theme),.scenery(scenery),.brightness(brightness),.level_hint(level_hint),
    .page(page), .pending_value(pending_value), .held(held),
    .hms         (hms       ),
    .ymd         (ymd       ),
    .date_ok     (date_ok   ),
    .field       (field     ),
    .weekday     (weekday   ),
    .editing     (editing   ),
    .rtc_ok      (rtc_ok    ),
    .tft_clk_9m  (tft_clk_9m),   //输入工作时钟,频率9MHz,1bit
    .sys_rst_n   (rst_n     ),   //输入复位信号,低电平有效,1bit
    .pix_x       (pix_x     ),   //输入TFT有效显示区域像素点X轴坐标,10bit
    .pix_y       (pix_y     ),   //输入TFT有效显示区域像素点Y轴坐标,10bit

    .pix_data    (pix_data  )    //输出像素点色彩信息,16bit

);

endmodule
