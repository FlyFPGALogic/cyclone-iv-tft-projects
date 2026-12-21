module display(
    input wire clk, rst_n, pixel_byte, input wire [7:0] data,
    input wire publish, output logic ack,
    input wire pclk, prst_n, input wire [9:0] x,y,
    input wire [2:0] fault, input wire [2:0] press,
    output wire failed, output logic restart_toggle, output logic [15:0] rgb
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
    logic [13:0] wr, rd;
    wire [14:0] write_addr={1'b0,wr}+(publish ? 15'd0 : 15'd10800);
    wire [14:0] read_addr={1'b0,rd}+(ack ? 15'd10800 : 15'd0);
    // Force 1024 x 9 mode. Otherwise Quartus may choose deep, narrow
    // primitives that waste the parity bits and exceed the 46-block budget.
    logic [8:0] bank_q [0:21];
    logic [4:0] selected_bank;
    always_ff @(posedge pclk) selected_bank<=read_addr[14:10];
    wire [8:0] word_q=bank_q[selected_bank];
    genvar b;
    generate for(b=0;b<22;b=b+1) begin : banks
        (* ramstyle = "M9K, no_rw_check" *) logic [8:0] mem [0:1023];
        always_ff @(posedge clk)
            if(left!=0 && lane==8 && write_addr[14:10]==b)
                mem[write_addr[9:0]]<={lit,assembly};
        always_ff @(posedge pclk) bank_q[b]<=mem[read_addr[9:0]];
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
    logic [1:0] theme,active_theme;
    logic [3:0] col,col_q;
    logic [9:0] xq,yq;
    wire picture=x>=60 && x<420 && y>=1 && y<=270;
    always_ff @(posedge pclk or negedge prst_n)
        if(!prst_n) begin
            ack<=0; paused<=0; hold_one<=0; playing<=0; theme<=0;
            active_theme<=0; restart_toggle<=0; in_picture<=0;
            col<=0; col_q<=0; rd<=0; xq<=0; yq<=0;
        end else begin
            xq<=x; yq<=y; col_q<=col; in_picture<=picture;
            if(press[0]) paused<=~paused;
            if(press[1]) theme<=theme+1'b1;
            if(press[2]) begin restart_toggle<=~restart_toggle; paused<=0; end
            if(x==0 && y==0) begin
                active_theme<=theme; col<=0; rd<=0;
                if(hold_one) hold_one<=0;
                else if(pub2!=ack && (!paused || !playing)) begin
                    playing<=1; ack<=pub2; hold_one<=1;
                end
            end else if(picture) begin
                if(col==8) begin
                    col<=0; rd<=rd==10799 ? 14'd0 : rd+1'b1;
                end else col<=col+1'b1;
            end
        end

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
        end else if(paused && yq>=124 && yq<148 &&
                     ((xq>=23 && xq<28) || (xq>=33 && xq<38))) rgb=16'hbdf7;
    end
endmodule
