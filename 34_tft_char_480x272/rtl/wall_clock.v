// All logic runs on the TFT pixel clock. One millisecond is 9000 cycles.
module wall_clock #(
    parameter [23:0] DEFAULT_DATE = 24'h26_12_16,
    parameter integer MS_CYCLES = 9000,
    parameter integer I2C_QUARTER = 25
)(
    input  wire        clk,
    input  wire        rst_n,
    input  wire [3:0]  key_n,    // KEY4..KEY1
    input  wire [23:0] host_ymd,
    input  wire        host_set,
    input  wire        event_valid,
    input  wire [3:0]  contacts,
    input  wire [9:0]  raw_x,raw_y,
    output reg [1:0] theme, scenery,
    output reg [2:0] brightness,
    output wire level_hint,
    output reg  [1:0]  page,
    output reg  [23:0] pending_value,
    output wire [3:0]  held,
    output wire [23:0] ymd,
    output wire [2:0]  weekday,
    output reg  [1:0]  field,
    output reg         date_ok,
    output wire        scl,
    inout  wire        sda,
    output reg  [23:0] hms,      // BCD HH_MM_SS
    output reg         editing,
    output reg         rtc_ok
);

reg [13:0] prescale;
wire ms = (prescale == MS_CYCLES-1);
always @(posedge clk or negedge rst_n)
    if (!rst_n) prescale <= 0;
    else if (ms) prescale <= 0;
    else prescale <= prescale + 1'b1;

wire [3:0] physical;
wire [3:0] press = page==0 ? physical : 4'd0;
genvar k;
generate
    for (k=0; k<4; k=k+1) begin : buttons
        clock_key #(.AUTO_REPEAT(k < 2)) button (
            .clk(clk), .rst_n(rst_n), .ms(ms), .key_n(key_n[k]), .press(physical[k])
        );
    end
endgenerate

// Calendar range 2000-2099. BCD is retained up to the display interface.
function [7:0] step_bcd;
    input [7:0] val, low, high;
    input down;
    begin
        if (down)
            step_bcd = (val == low) ? high : val - ((val[3:0] == 0) ? 8'h07 : 8'h01);
        else
            step_bcd = (val == high) ? low : val + ((val[3:0] == 9) ? 8'h07 : 8'h01);
    end
endfunction

function [7:0] decimal_value;
    input [7:0] val;
    begin
        decimal_value = val[7:4]*8'd10 + {4'd0,val[3:0]};
    end
endfunction

function [7:0] last_day;
    input [7:0] yy, mo;
    begin
        case (mo)
            8'h02: last_day = ((yy[4] == yy[1]) && !yy[0]) ? 8'h29 : 8'h28;
            8'h04,8'h06,8'h09,8'h11: last_day = 8'h30;
            default: last_day = 8'h31;
        endcase
    end
endfunction

function valid_date;
    input [23:0] value;
    begin
        valid_date = value[23:20]<=9 && value[19:16]<=9 &&
            value[15:8]>=1 && value[15:8]<=8'h12 && value[11:8]<=9 &&
            value[7:0]>=1 && value[7:0]<=last_day(value[23:16],value[15:8]) &&
            value[3:0]<=9;
    end
endfunction

function [23:0] tomorrow;
    input [23:0] value;
    reg [7:0] yy, mo, dd;
    begin
        {yy,mo,dd} = value;
        if (dd == last_day(yy,mo)) begin
            dd = 1;
            if (mo == 8'h12) yy = step_bcd(yy,0,8'h99,0);
            mo = step_bcd(mo,1,8'h12,0);
        end else dd = step_bcd(dd,1,8'h31,0);
        tomorrow = {yy,mo,dd};
    end
endfunction

function [23:0] adjust;
    input [23:0] value;
    input [1:0] part;
    input down;
    reg [7:0] yy,mo,dd;
    begin
        {yy,mo,dd} = value;
        case (part)
            1: yy = step_bcd(yy,0,8'h99,down);
            2: mo = step_bcd(mo,1,8'h12,down);
            3: dd = step_bcd(dd,1,last_day(yy,mo),down);
        endcase
        if (dd > last_day(yy,mo)) dd = last_day(yy,mo);
        adjust = {yy,mo,dd};
    end
endfunction

// 2000-01-01 was Saturday. Jan/Feb exclude this year's leap day.
// Always recompute the weekday, even if the chip has a stale weekday register.
function [2:0] day_of_week;
    input [23:0] value;
    reg [7:0] yy, days;
    reg [2:0] offset;
    begin
        yy = decimal_value(value[23:16]);
        case (value[15:8])
            8'h02,8'h03,8'h11: offset=3;
            8'h04,8'h07: offset=6;
            8'h05: offset=1;
            8'h06: offset=4;
            8'h08: offset=2;
            8'h09,8'h12: offset=5;
            default: offset=0;
        endcase
        days = 8'd5 + yy + ((yy + 8'd3) >> 2) + {5'd0,offset} +
               decimal_value(value[7:0]);
        if (value[15:8]>2 && yy[1:0]==0) days = days + 1'b1;
        days = days % 8'd7;
        day_of_week = days[2:0];
    end
endfunction

wire [7:0] hh = hms[23:16];
wire [7:0] mm = hms[15:8];
wire [7:0] ss = hms[7:0];
wire [7:0] hour_plus = step_bcd(hh,0,8'h23,0);
wire [7:0] min_plus  = step_bcd(mm,0,8'h59,0);
wire [23:0] next_second = {
    (hms[15:0] == 16'h5959) ? hour_plus : hh,
    (ss == 8'h59) ? min_plus : mm, step_bcd(ss,0,8'h59,0)
};

reg [23:0] calendar, draft;
assign ymd = (field != 0) ? draft : calendar;
assign weekday = day_of_week(ymd);

wire busy, done, error;
// The live calendar and RTC keep running while the user edits a separate copy.
wire [3:0] action;
touch_keys touch(.clk(clk),.rst_n(rst_n),.ms(ms),.event_valid(event_valid),
    .contacts(contacts),.raw_x(raw_x),.raw_y(raw_y),.page(page),
    .action(action),.held(held));
function [1:0] cycle3;
    input [1:0] v;
    input minus;
    begin
        cycle3=minus ? (v==0 ? 2'd2 : v-1'b1) : (v==2 ? 2'd0 : v+1'b1);
    end
endfunction
reg [6:0] backup;
reg [10:0] hint;
assign level_hint = hint!=0;
wire touch_save = (page==1 || page==2) && action==10;
wire [1:0] item = action<=4 ? 2'd1 : action<=6 ? 2'd2 : 2'd3;
reg [15:0] idle_ms;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        theme<=0; scenery<=0; brightness<=5; hint<=0; backup<=0;
        page<=0; pending_value<=0; idle_ms<=0;
    end else if (page==0) begin
        idle_ms<=0;
        if(ms && hint!=0) hint<=hint-1'b1;
        if (!editing && field==0 && !(|physical) && !host_set) begin
          case(action)
            11: scenery<=cycle3(scenery,0);
            12,13: theme<=cycle3(theme,action[0]);
            14,15: begin
                hint<=1200;
                if(action==14 && brightness<5) brightness<=brightness+1'b1;
                if(action==15 && brightness>1) brightness<=brightness-1'b1;
            end
            1,2,3: begin
            hint<=0; backup<={theme,scenery,brightness};
            page<=action[1:0];
            pending_value<=action==1 ? calendar : hms;
            end
          endcase
        end
    end else begin
        if (action!=0 || held!=0) idle_ms<=0;
        else if (ms) idle_ms<=idle_ms+1'b1;
        if (action==9 || action==10 || physical[3] || idle_ms==60000) begin
            if(page==3 && action!=10) {theme,scenery,brightness}<=backup;
            page<=0;
        end else if(page==3) begin
            case(action)
                3,4: theme<=cycle3(theme,action[0]);
                5,6: scenery<=cycle3(scenery,action[0]);
                7: if(brightness>1) brightness<=brightness-1'b1;
                8: if(brightness<5) brightness<=brightness+1'b1;
            endcase
        end
        else if (action>=3 && action<=8) begin
            if (page==1) pending_value<=adjust(pending_value,item,action[0]);
            else case (item)
                1: pending_value[23:16]<=step_bcd(pending_value[23:16],0,8'h23,action[0]);
                2: pending_value[15:8]<=step_bcd(pending_value[15:8],0,8'h59,action[0]);
                3: pending_value[7:0]<=step_bcd(pending_value[7:0],0,8'h59,action[0]);
            endcase
        end
    end
end
wire [55:0] sample;
wire [23:0] sample_date = {sample[55:40], sample[31:24]};
wire [23:0] sample_time = sample[23:0];
reg [47:0] previous;
reg [6:0] poll_ms;
reg save_pending, writing, local_only, have_sample;
wire from_host = host_set && valid_date(host_ymd) && !editing && field==0 && page==0 && !(|press);
wire confirm = press[2] || from_host || touch_save;
wire start = !busy && !done && !editing && !(|press) && !confirm &&
             (save_pending || (!local_only && poll_ms == 0));
pcf8563_bus #(.QUARTER(I2C_QUARTER)) bus (
    .clk(clk), .rst_n(rst_n), .start(start), .write_time(save_pending),
    .time_in({calendar[23:8],5'd0,day_of_week(calendar),calendar[7:0],hms}),
    .time_out(sample), .busy(busy), .done(done),
    .error(error), .scl(scl), .sda(sda)
);

// A legacy RTC may have good time but no date. Handle these independently.
wire valid = (sample[23:16] <= 8'h23) && (sample[19:16] <= 9) &&
             (sample[15:12] <= 5) && (sample[11:8] <= 9) &&
             (sample[7:4] <= 5) && (sample[3:0] <= 9);
wire fresh = done && !writing && !error && valid && !save_pending &&
             !local_only && (!have_sample || {sample_date,sample_time} != previous);

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        poll_ms <= 0;
        save_pending <= 0;
        writing <= 0;
        local_only <= 0;
    end else begin
        if (start) begin
            poll_ms <= 100;
            writing <= save_pending;
            save_pending <= 0;
        end else if (ms && poll_ms != 0) poll_ms <= poll_ms - 1'b1;
        if (done && writing) local_only <= error;
        if (confirm) save_pending <= 1;
    end
end

// KEY4 steps through year/month/day. The live clock keeps running in this mode.
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        field <= 0;
        draft <= 0;
    end else if (press[2]) field <= 0;
    else if (press[3] && !editing) begin
        if (field == 0) draft <= calendar;
        field <= (field==3) ? 2'd1 : field + 1'b1;
    end else if (field != 0 && (|press[1:0]))
        draft <= adjust(draft,field,press[1]);
end

reg [9:0] elapsed_ms;
reg [10:0] age_ms;
wire time_key = field == 0 && !press[3] && (|press[1:0]);
wire save_date = from_host || (field != 0 && press[2]);
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        hms <= 0;
        calendar <= DEFAULT_DATE;
        date_ok <= 0;
        editing <= 0;
        rtc_ok <= 0;
        have_sample <= 0;
        previous <= 0;
        elapsed_ms <= 0;
        age_ms <= 0;
    end else if (confirm || time_key) begin
        if (touch_save && page==1)
            calendar <= pending_value;
        else if (touch_save) begin
            hms <= pending_value;
            elapsed_ms <= 0;
        end else if (save_date)
            calendar <= from_host ? host_ymd : draft;
        else begin
            hms <= {press[0] ? hour_plus : hh, press[1] ? min_plus : mm, 8'h00};
            elapsed_ms <= 0;
        end
        editing <= !confirm;
        rtc_ok <= 0;
        date_ok <= 0;
        have_sample <= 0;
        age_ms <= 0;
    end else if (!editing) begin
        if (fresh) begin
            hms <= sample_time;
            if (valid_date(sample_date)) calendar <= sample_date;
            else if (hms == 24'h235959 && sample_time == 0)
                calendar <= tomorrow(calendar);
            date_ok <= valid_date(sample_date);
            previous <= {sample_date,sample_time};
            have_sample <= 1;
            rtc_ok <= 1;
            elapsed_ms <= 0;
            age_ms <= 0;
        end else if (ms) begin
            if (elapsed_ms == 999) begin
                hms <= next_second;
                if (hms == 24'h235959) calendar <= tomorrow(calendar);
                elapsed_ms <= 0;
            end else elapsed_ms <= elapsed_ms + 1'b1;
            if (age_ms < 1200) age_ms <= age_ms + 1'b1;
            else rtc_ok <= 0;
        end
    end
end
endmodule

// Active-low keys, two-stage synchronizer, 20 ms debounce on both edges.
module clock_key #(parameter AUTO_REPEAT = 1)(
    input wire clk, rst_n, ms, key_n,
    output reg press
);
reg meta, down, held;
reg [4:0] debounce;
reg [9:0] delay_ms;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        meta <= 0;
        down <= 0;
        held <= 0;
        press <= 0;
        debounce <= 0;
        delay_ms <= 0;
    end else begin
        meta <= !key_n;
        down <= meta;
        press <= 0;
        if (ms) begin
            if (down != held) begin
                if (debounce == 19) begin
                    held <= down;
                    press <= down;
                    debounce <= 0;
                    delay_ms <= 599;
                end else debounce <= debounce + 1'b1;
            end else begin
                debounce <= 0;
                if (AUTO_REPEAT && held) begin
                    if (delay_ms == 0) begin
                        press <= 1;
                        delay_ms <= 119;
                    end else delay_ms <= delay_ms - 1'b1;
                end
            end
        end
    end
end
endmodule
