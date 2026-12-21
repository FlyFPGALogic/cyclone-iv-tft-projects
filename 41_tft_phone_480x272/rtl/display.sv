module display(
    input wire clk, rst_n, pixel_byte, input wire [7:0] data,
    input wire publish, output logic ack,
    input wire pclk, prst_n, input wire [9:0] x,y,
    input wire [2:0] fault, input wire [3:0] press,
    input wire standby,input wire [14:0] boot_addr,input wire [1:0] tile_pos,
    output wire [8:0] boot_word,output wire [5:0] sky_index,
    input wire restore_we,input wire [14:0] restore_addr,input wire [7:0] restore_data,
    output wire streaming,failed, output logic restart_toggle, output logic [15:0] rgb
);
    // Nine dithered pixels per M9K word, two banks of 10800 words.
    logic [7:0] shift;
    logic [2:0] left;
    logic [3:0] lane;
    logic [7:0] assembly;
    // Ordered 2x2 screen. A 360-pixel row contains 40 nine-pixel words.
    logic [5:0] wx;
    logic odd;
    wire even_col=!(lane[0]^wx[0]);
    wire lit=shift[1:0]==3 || (shift[1] && (even_col || odd)) ||
             (shift[0] && even_col && !odd);
    logic [13:0] wr;
    logic portrait,want_portrait;
    // Center sampling from 360x270 to 272x204. Q16 is exact after
    // truncation for i=0..271: floor((2*i+1)*45/68).
    function automatic [8:0] scale(input [8:0] i);
        logic [25:0] t;
        begin
            t=i*26'd86739+26'd43369;
            scale=t[24:16];
        end
    endfunction
    // Native scan (x,y) corresponds to portrait (y,479-x).
    wire [8:0] src_x=portrait ? scale(y[8:0]) : x[8:0]-9'd60;
    wire [8:0] src_y=portrait ? scale(9'd341-x[8:0]) : y[8:0]-9'd1;
    // Multiplication by 911/8192 gives exact floor(x/9) for 0..359.
    wire [18:0] quotient=src_x*19'd911;
    wire [5:0] word_x=quotient[18:13];
    wire [3:0] col=src_x[3:0]-word_x[3:0]*4'd9;
    wire picture=portrait ? (x>=138 && x<342 && y<272) :
                            (x>=60 && x<420 && y>=1 && y<=270);
    wire [13:0] rd=picture ? src_y*14'd40+{8'd0,word_x} : 14'd0;
    wire [8:0] store_data=restore_we ? {1'b0,restore_data} : {lit,assembly};
    wire [14:0] write_addr=restore_we ? restore_addr : {1'b0,wr}+(publish ? 15'd0 : 15'd10800);
    wire [14:0] read_addr=standby ? boot_addr : {1'b0,rd}+(ack ? 15'd10800 : 15'd0);
    // Force 1024 x 9 mode. Otherwise Quartus may choose deep, narrow
    // primitives that waste the parity bits and exceed the 46-block budget.
    logic [8:0] bank_q [0:21];
    logic [4:0] selected_bank;
    always_ff @(posedge pclk) selected_bank<=read_addr[14:10];
    wire [8:0] word_q=bank_q[selected_bank];
    // During standby banks 0..20 supply font or tile indices. The last
    // bank looks up one of four pixels in each tile on the next cycle.
    logic [1:0] tile_q;
    always_ff @(posedge pclk) tile_q<=tile_pos;
    assign boot_word=word_q;
    assign sky_index=bank_q[21][5:0];
    genvar b;
    generate for(b=0;b<22;b=b+1) begin : banks
        wire [9:0] ra=(b==21 && standby) ? {word_q[7:0],tile_q} : read_addr[9:0];
        wire we=(restore_we || (left!=0 && lane==8)) && write_addr[14:10]==b;
`ifdef FAST_RAM
        // Plain synchronous model for simulation with the SPI reader. Never selected
        // during synthesis or boot verification with the vendor RAM model.
        logic [8:0] pixels [0:1023];
        always_ff @(posedge clk)
            if(we) pixels[write_addr[9:0]]<=store_data;
        always_ff @(posedge pclk) bank_q[b]<=pixels[ra];
`else
        localparam FILE_NAME=
            b==0 ? "boot00.mif" :
            b==1 ? "boot01.mif" :
            b==2 ? "boot02.mif" :
            b==3 ? "boot03.mif" :
            b==4 ? "boot04.mif" :
            b==5 ? "boot05.mif" :
            b==6 ? "boot06.mif" :
            b==7 ? "boot07.mif" :
            b==8 ? "boot08.mif" :
            b==9 ? "boot09.mif" :
            b==10 ? "boot10.mif" :
            b==11 ? "boot11.mif" :
            b==12 ? "boot12.mif" :
            b==13 ? "boot13.mif" :
            b==14 ? "boot14.mif" :
            b==15 ? "boot15.mif" :
            b==16 ? "boot16.mif" :
            b==17 ? "boot17.mif" :
            b==18 ? "boot18.mif" :
            b==19 ? "boot19.mif" :
            b==20 ? "boot20.mif" :
            "boot21.mif";
        altsyncram #(
            .operation_mode("DUAL_PORT"), .intended_device_family("Cyclone IV E"),
            .width_a(9),.width_b(9),.widthad_a(10),.widthad_b(10),
            .numwords_a(1024),.numwords_b(1024),.width_byteena_a(1),
            .address_reg_b("CLOCK1"),.outdata_reg_b("UNREGISTERED"),
            .read_during_write_mode_mixed_ports("DONT_CARE"),
            .power_up_uninitialized("FALSE"),.ram_block_type("M9K"),
            .init_file(FILE_NAME)
        ) ram(.clock0(clk),.clock1(pclk),.address_a(write_addr[9:0]),
              .data_a(store_data),.wren_a(we),.address_b(ra),.q_b(bank_q[b]),
              .clocken0(1'b1),.clocken1(1'b1),.clocken2(1'b1),.clocken3(1'b1),
              .addressstall_a(1'b0),.addressstall_b(1'b0),.aclr0(1'b0),.aclr1(1'b0),
              .rden_a(1'b1),.rden_b(1'b1),.byteena_a(1'b1),.byteena_b(1'b1),
              .data_b(9'd0),.wren_b(1'b0));
`endif
    end endgenerate

    always_ff @(posedge clk or negedge rst_n)
        if(!rst_n) begin
            shift<=0; left<=0; lane<=0; assembly<=0; wx<=0; odd<=0; wr<=0;
        end else if(pixel_byte) begin
            // Decoder output strobes are at least five clocks apart.
            shift<=data; left<=4;
        end else if(left!=0) begin
            shift<=shift>>2; left<=left-1'b1;
            assembly<={lit,assembly[7:1]};
            if(lane==8) begin
                if(wx==39) begin wx<=0; odd<=~odd; end
                else wx<=wx+1'b1;
                lane<=0; wr<=(wr==10799) ? 14'd0 : wr+1'b1;
            end else lane<=lane+1'b1;
        end

    logic [2:0] err1,err2;
    logic pub1,pub2;
    always_ff @(posedge pclk or negedge prst_n)
        if(!prst_n) begin pub1<=0; pub2<=0; err1<=0; err2<=0; end
        else begin pub1<=publish; pub2<=pub1; err1<=fault; err2<=err1; end

    assign failed=err2!=0;
    logic paused,hold_one,playing,in_picture;
    assign streaming=playing && !paused && !failed;
    logic [1:0] theme,active_theme;
    logic [3:0] col_q;
    logic [9:0] xq,yq;

    always_ff @(posedge pclk or negedge prst_n)
        if(!prst_n) begin
            ack<=0; paused<=0; hold_one<=0; playing<=0; theme<=0;
            active_theme<=0; restart_toggle<=0; in_picture<=0;
            portrait<=0; want_portrait<=0; col_q<=0; xq<=0; yq<=0;
        end else begin
            xq<=x; yq<=y; col_q<=col; in_picture<=picture;
            if(press[3]) want_portrait<=~want_portrait;
            if(press[0]) paused<=~paused;
            if(press[1]) theme<=theme+1'b1;
            if(press[2]) begin restart_toggle<=~restart_toggle; paused<=0; end
            if(x==0 && y==0) begin
                active_theme<=theme; portrait<=want_portrait;
                if(hold_one) hold_one<=0;
                else if(pub2!=ack && (!paused || !playing)) begin
                    playing<=1; ack<=pub2; hold_one<=1;
                end
            end
        end

    // A fixed button on the black border. The arrow pair is symmetric
    // under a half turn and never overlaps video or the home gesture.
    wire [9:0] bx=xq-10'd428, by=yq-10'd214;
    wire button=bx<44 && by<44;
    wire [5:0] ax=bx<22 ? 6'd43-bx[5:0] : bx[5:0];
    wire [5:0] ay=by<22 ? 6'd43-by[5:0] : by[5:0];
    wire [6:0] bevel={1'b0,ax}+{1'b0,ay};
    wire [5:0] u=by<22 ? bx[5:0] : 6'd43-bx[5:0];
    wire [5:0] v=by<22 ? by[5:0] : 6'd43-by[5:0];
    wire [5:0] delta=v>=10 ? v-6'd10 : 6'd10-v;
    wire arrow=(u>=9 && u<=11 && v>=10 && v<=20) ||
               (u>=10 && u<=26 && v>=9 && v<=11) ||
               (delta<=5 && u+delta>=25 && u+delta<=28);
    wire device_edge=portrait ? (ax<=29 && ay<=26 && (ax>=28 || ay>=25)) :
                                (ax<=26 && ay<=29 && (ax>=25 || ay>=28));
    wire [1:0] level={2{word_q[col_q]}};
    wire ink;
    wire [1:0] line_q;
    status_text status(.pclk(pclk),.x(x),.y(y),.code(err2),.ink(ink),.line_q(line_q));
    always_comb begin
        rgb=16'h0000;
        if(err2!=0 || !playing) begin
            rgb=16'h0064;
            if(ink) case(line_q)
                0: rgb=err2!=0 ? 16'hfe8b : 16'h7eff;
                3: rgb=16'h7eff;
                default: rgb=16'hffff;
            endcase
            else if(yq==87 && xq>=64 && xq<416) rgb=16'h22ac;
        end else if(in_picture) begin
            case({active_theme,level})
                0: rgb=16'h0022; 1: rgb=16'h228d; 2: rgb=16'h75d9; 3: rgb=16'hefff;
                4: rgb=16'h0000; 5: rgb=16'h52aa; 6: rgb=16'had55; 7: rgb=16'hffff;
                8: rgb=16'h1003; 9: rgb=16'h712b; 10: rgb=16'hfaee; 11: rgb=16'hff36;
                12: rgb=16'h0804; 13: rgb=16'h416e; 14: rgb=16'hb43b; 15: rgb=16'hff5f;
                default: rgb=0;
            endcase
        end else if(button && bevel<=79) begin
            rgb=(ax==43 || ay==43 || bevel==79) ? 16'h0418 : 16'h08eb;
            if(arrow) rgb=16'h27ff;
            if(device_edge) rgb=16'hdfff;
        end else if(paused && portrait && xq>=84 && xq<108 &&
              ((yq>=128 && yq<133) || (yq>=139 && yq<144))) rgb=16'hbdf7;
        else if(paused && !portrait && yq>=124 && yq<148 &&
                     ((xq>=23 && xq<28) || (xq>=33 && xq<38))) rgb=16'hbdf7;
    end
endmodule
