// USB-Blaster temporary SDHC bridge. Host locks device across the transaction.
// IR1 = 96-bit status, IR2 = 160-bit request, IR3 = PackBits input, IR4 = readback.
// A write requires a valid envelope, bounded block count and matching expanded CRC32.
// Every accepted write is followed by a physical readback, not an SRAM echo.
module sd_bridge(input wire sys_clk,sys_rst_n,sd_miso,output wire sd_clk,sd_cs_n,sd_mosi,tft_bl);
    assign tft_bl=0;
    logic [7:0] por=0;
    always_ff @(posedge sys_clk or negedge sys_rst_n)
        if(!sys_rst_n) por<=0; else por<={por[6:0],1'b1};
    wire rst_n=por[7];
    wire tck,tdi,cdr,sdr,udr,tdo;
    wire [2:0] ir;
    sld_virtual_jtag #(.sld_auto_instance_index("NO"),.sld_instance_index(0),.sld_ir_width(3)) vj(
        .tck(tck),.tdi(tdi),.tdo(tdo),.ir_in(ir),.ir_out(3'b0),
        .virtual_state_cdr(cdr),.virtual_state_sdr(sdr),.virtual_state_udr(udr));

    logic [159:0] shift=0, request=0;
    logic [95:0] status;
    logic [16:0] bits=0;
    logic toggle=0;
    logic [7:0] in_byte=0;
    logic [7:0] packed_mem[0:8191];
    logic [7:0] result_mem[0:4095];
    logic [7:0] result_q;
    wire [14:0] ahead=bits[14:0]+1'b1;
    wire [11:0] result_addr=cdr ? 12'd0 : ahead[14:3];
    assign tdo=ir==4 ? result_q[bits[2:0]] : shift[0];
    always_ff @(posedge tck) begin
        result_q<=result_mem[result_addr];
        if(cdr) begin
            bits<=0; shift<={64'b0,status};
        end else if(sdr) begin
            bits<=bits+1'b1;
            shift<={tdi,shift[159:1]};
            in_byte<={tdi,in_byte[7:1]};
            if(ir==3 && bits[2:0]==7 && !bits[16])
                packed_mem[bits[15:3]]<={tdi,in_byte[7:1]};
        end
        if(udr && ir==2 && bits==160) begin
            request<=shift; toggle<=~toggle;
        end
    end
    logic [2:0] sync_req;
    always_ff @(posedge sys_clk or negedge rst_n)
        if(!rst_n) sync_req<=0; else sync_req<={sync_req[1:0],toggle};
    wire new_cmd=sync_req[2]^sync_req[1];
    wire [7:0] op=request[143:136];
    wire [7:0] count=request[127:120];
    wire [31:0] sector=request[95:64];
    wire envelope=request[159:144]==16'hb173 && request[111:96]==16'hc59a &&
        request[119:112]==~count && request[63:32]==~sector && count!=0 && count<=64;
    logic [31:0] lba, expected, crc;
    logic [6:0] blocks, remaining;
    logic [7:0] seq, code;
    logic start, writing, verifying;
    wire ready,valid,done,error;
    wire [7:0] data;
    wire [14:0] wr_addr;
    logic [7:0] staging[0:32767];
    logic [7:0] wr_data;
    logic [15:0] pos;
    logic [13:0] index;
    logic [7:0] enc, run_value;
    logic [6:0] more;
    typedef enum logic [3:0] {IDLE,READ_SECTOR,READ_WAIT,FETCH,TAG,VALUE,LITERAL,
        REPEAT_VAL,VALIDATE,WRITE_WAIT,FINISH,NEXT_LITERAL,RUN_FETCH} fsm_t;
    fsm_t state;
    wire [7:0] plain=state==LITERAL ? enc : run_value;
    wire put=state==LITERAL || state==REPEAT_VAL;
    always_ff @(posedge sys_clk) begin
        enc<=packed_mem[index[12:0]];
        if(put) staging[pos[14:0]]<=plain;
        wr_data<=staging[wr_addr];
        if(valid && !verifying && pos<4096) result_mem[pos[11:0]]<=data;
    end
    sd_transport card(.clk(sys_clk),.rst_n(rst_n),.start(start),.writing(writing),
        .blocks(blocks),.lba(lba),.wr_addr(wr_addr),.wr_data(wr_data),
        .ready(ready),.valid(valid),.done(done),.error(error),.data(data),
        .sd_clk(sd_clk),.sd_cs_n(sd_cs_n),.sd_mosi(sd_mosi),.sd_miso(sd_miso));
    function automatic [31:0] digest(input [31:0] old,input [7:0] d);
        reg [31:0] z;
        integer i;
        begin
            z=old^{24'd0,d};
            for(i=0;i<8;i=i+1) z=(z>>1)^(z[0] ? 32'hedb88320 : 32'b0);
            digest=z;
        end
    endfunction
    always_ff @(posedge sys_clk) status<={32'h53444233,seq,code,pos,~crc};
    always_ff @(posedge sys_clk or negedge rst_n)
        if(!rst_n) begin
            state<=IDLE; start<=0; writing<=0; verifying<=0; seq<=0; code<=1;
            expected<=0; blocks<=0; remaining<=0; lba<=0; crc<='1;
            pos<=0; index<=0; more<=0; run_value<=0;
        end else begin
            start<=0;
            if(error) begin code<=8'he1; state<=IDLE; end
            else case(state)
                IDLE: if(ready) begin
                    if(code==1) code<=0;
                    if(new_cmd) begin
                        seq<=request[135:128]; lba<=sector; expected<=request[31:0];
                        blocks<=count[6:0]; remaining<=count[6:0]; code<=2;
                        verifying<=0; writing<=0; pos<=0; index<=0; crc<='1;
                        if(!envelope) code<=8'he2;
                        else if(op==8'h52) state<=READ_SECTOR;
                        else if(op==8'ha6 && sector!=0) state<=FETCH;
                        else code<=8'he2;
                    end
                end
                READ_SECTOR: begin writing<=0; start<=1; state<=READ_WAIT; end
                READ_WAIT: begin
                    if(valid) begin pos<=pos+1'b1; crc<=digest(crc,data); end
                    if(done) begin
                        if(remaining==1) state<=FINISH;
                        else begin
                            remaining<=remaining-1'b1; lba<=lba+1'b1; state<=READ_SECTOR;
                        end
                    end
                end
                FINISH: begin
                    code<=(verifying && ~crc!=expected) ? 8'he4 : 0;
                    state<=IDLE;
                end
                // Prefetch the next literal using one extra cycle between literals.
                FETCH: state<=TAG;
                TAG: begin
                    index<=index+1'b1; more<=enc[6:0];
                    if(index>=8191) begin code<=8'he3; state<=IDLE; end
                    else state<=VALUE;
                end
                VALUE: begin
                    if(enc[7]) state<=RUN_FETCH;
                    else state<=LITERAL;
                end
                LITERAL,REPEAT_VAL: begin
                    pos<=pos+1'b1; crc<=digest(crc,plain);
                    if(state==LITERAL) index<=index+1'b1;
                    if(pos+1'b1=={blocks,9'b0}) begin
                        if(more!=0) begin code<=8'he3; state<=IDLE; end
                        else state<=VALIDATE;
                    end else if(more==0) state<=FETCH;
                    else begin
                        more<=more-1'b1;
                        if(state==LITERAL) state<=NEXT_LITERAL;
                    end
                end
                RUN_FETCH: begin run_value<=enc; index<=index+1'b1; state<=REPEAT_VAL; end
                NEXT_LITERAL: state<=LITERAL;
                VALIDATE: if(~crc!=expected || index>8192) begin
                    code<=8'he3; state<=IDLE;
                end else begin writing<=1; start<=1; state<=WRITE_WAIT; end
                WRITE_WAIT: if(done) begin
                    verifying<=1; pos<=0; crc<='1; state<=READ_SECTOR;
                end
                default: state<=IDLE;
            endcase
        end
endmodule
