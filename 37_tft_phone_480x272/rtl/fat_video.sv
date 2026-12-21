// FAT32, 512-byte logical sectors. Follow the FAT for both directory and file.
// Only read access is exposed. No contiguous-allocation assumption.
module fat_video(
    input wire clk, rst_n, ready, valid, done, input wire [7:0] data,
    output logic start, output logic [31:0] lba,
    output wire pixel_byte, output logic publish, input wire ack,
    output logic [2:0] fault, input wire restart, output logic byte_mode,
    output wire stall, output wire [7:0] video_data
);
    typedef enum logic [2:0] {BOOT, ROOT, FAT, HEADER, MOVIE, PROBE1, PROBE512} kind_t;
    typedef enum logic [3:0] {INIT, ISSUE, READ, CHECK, ADDRESS, ADVANCE,
                             HOLD, HALT, REWIND} state_t;
    state_t state;
    kind_t kind, resume_kind;
    logic [8:0] pos;
    logic [31:0] base, part, fat_start, data_start, fat_size, total_sectors;
    logic [15:0] sector_size, reserved;
    logic [7:0] spc, fats, sec;
    logic [27:0] root_cluster, cluster, next_cluster, first_cluster, entry_cluster;
    logic [31:0] entry_bytes, file_bytes, magic;
    logic [31:0] boot_id, probe_id, probe_tail;
    logic [15:0] signature, frames, frame_no;
    logic [5:0] block_no;
    logic match_name, found, dir_end, rewind_pending;
    logic [15:0] dir_budget;
    wire [4:0] offset=pos[4:0];
    // Little endian 8.3 name "VIDEO   BIN".
    localparam logic [87:0] NAME="NIB   OEDIV";
    wire [31:0] relative_sector=(cluster-28'd2)*spc;
    wire [31:0] expected_size=({16'b0,frames}<<14)+({16'b0,frames}<<13)+512;
    logic [31:0] compact_size;
    wire compact=magic==32'h32544654;
    wire payload=valid && state==READ && kind==MOVIE;
    wire [7:0] sectors,unpacked;
    wire emit,complete;
    run_decoder decoder(.clk(clk),.rst_n(rst_n),.input_valid(payload && compact),
        .first(block_no==0 && pos==0),.value(data),.sectors(sectors),.stall(stall),
        .emit(emit),.out_byte(unpacked),.complete(complete));
    assign video_data=compact ? unpacked : data;
    assign pixel_byte=compact ? emit : (payload && (block_no!=47 || pos<236));
    task automatic stop_read(input logic [2:0] reason);
        begin fault<=reason; state<=HALT; end
    endtask
    always_ff @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin
            state<=INIT; kind<=BOOT; start<=0; base<=0; lba<=0; pos<=0;
            byte_mode<=0; boot_id<=0; probe_id<=0; probe_tail<=0;
            publish<=0; fault<=0; found<=0; dir_end<=0; dir_budget<=0;
            rewind_pending<=0; sec<=0; block_no<=0; frame_no<=0;
            match_name<=0; first_cluster<=0; file_bytes<=0; frames<=0;
            cluster<=0; resume_kind<=ROOT; next_cluster<=0;
            part<=0; fat_start<=0; data_start<=0; fat_size<=0;
            total_sectors<=0; sector_size<=0; reserved<=0;
            spc<=0; fats<=0; root_cluster<=0; entry_cluster<=0;
            entry_bytes<=0; magic<=0; signature<=0; compact_size<=0;
        end else begin
            start<=0;
            if(restart) rewind_pending<=1;
            case(state)
                INIT: if(ready) state<=ISSUE;
                ISSUE: if(byte_mode && lba[31:23]!=0) stop_read(4);
                       else begin pos<=0; start<=1; state<=READ; end
                READ: begin
                    if(valid) begin
                        pos<=pos+1'b1;
                        case(kind)
                            BOOT: case(pos)
                                0,1,2,3: boot_id<={data,boot_id[31:8]};
                                11,12: sector_size<={data,sector_size[15:8]};
                                13: spc<=data;
                                14,15: reserved<={data,reserved[15:8]};
                                16: fats<=data;
                                32,33,34,35: total_sectors<={data,total_sectors[31:8]};
                                36,37,38,39: fat_size<={data,fat_size[31:8]};
                                44: root_cluster[7:0]<=data;
                                45: root_cluster[15:8]<=data;
                                46: root_cluster[23:16]<=data;
                                47: root_cluster[27:24]<=data[3:0];
                                454,455,456,457: part<={data,part[31:8]};
                                510,511: signature<={data,signature[15:8]};
                                default: ;
                            endcase
                            PROBE1,PROBE512: case(pos)
                                0,1,2,3: probe_id<={data,probe_id[31:8]};
                                484,485,486,487: probe_tail<={data,probe_tail[31:8]};
                                default: ;
                            endcase
                            ROOT: if(!found && !dir_end) begin
                                if(offset==0) begin
                                    match_name<=data=="V";
                                    if(data==0) dir_end<=1;
                                end else if(offset<11) begin
                                    if(data!=NAME[offset*8 +: 8]) match_name<=0;
                                end else case(offset)
                                    11: if((data & 8'h18)!=0) match_name<=0;
                                    20: entry_cluster[23:16]<=data;
                                    21: entry_cluster[27:24]<=data[3:0];
                                    26: entry_cluster[7:0]<=data;
                                    27: entry_cluster[15:8]<=data;
                                    28,29,30: entry_bytes[offset[1:0]*8 +: 8]<=data;
                                    31: if(match_name) begin
                                        found<=1; first_cluster<=entry_cluster;
                                        file_bytes<={data,entry_bytes[23:0]};
                                    end
                                    default: ;
                                endcase
                            end
                            FAT: if(pos[8:2]==cluster[6:0]) case(pos[1:0])
                                0: next_cluster[7:0]<=data;
                                1: next_cluster[15:8]<=data;
                                2: next_cluster[23:16]<=data;
                                3: next_cluster[27:24]<=data[3:0];
                            endcase
                            HEADER: case(pos)
                                0,1,2,3: magic<={data,magic[31:8]};
                                4,5: frames<={data,frames[15:8]};
                                10,11,12,13: compact_size<={data,compact_size[31:8]};
                                default: ;
                            endcase
                            default: ;
                        endcase
                    end
                    if(done) state<=CHECK;
                end
                CHECK: case(kind)
                    BOOT: begin
                        if(signature!=16'haa55) stop_read(2);
                        else if(sector_size==512 && spc!=0 && (spc & (spc-1'b1))==0 &&
                                (fats==1 || fats==2) && reserved!=0 && fat_size!=0 &&
                                root_cluster>=2 && total_sectors!=0) begin
                            fat_start<=base+reserved;
                            data_start<=base+reserved+fat_size+(fats==2 ? fat_size : 0);
                            cluster<=root_cluster;
                            if(base==0) begin
                                kind<=PROBE1; lba<=1; state<=ISSUE;
                            end else begin kind<=ROOT; state<=ADDRESS; end
                        end else if(base==0 && part!=0) begin
                            lba<=part; base<=part; state<=ISSUE;
                        end else stop_read(2);
                    end
                    // On this card 0..511 alias the boot record even though
                    // OCR advertises block addressing. Confirm both FAT32
                    // FSInfo signatures at byte offset 512 before scaling.
                    PROBE1: if(probe_id==boot_id) begin
                        kind<=PROBE512; lba<=512; state<=ISSUE;
                    end else begin kind<=ROOT; state<=ADDRESS; end
                    PROBE512: begin
                        byte_mode<=probe_id==32'h41615252 && probe_tail==32'h61417272;
                        kind<=ROOT; state<=ADDRESS;
                    end
                    ROOT: begin
                        dir_budget<=dir_budget+1'b1;
                        if(found) state<=REWIND;
                        else if(dir_end || &dir_budget) stop_read(3);
                        else state<=ADVANCE;
                    end
                    FAT: begin
                        if(next_cluster<2 || next_cluster>=28'hffffff0 || next_cluster==cluster)
                            stop_read(resume_kind==ROOT ? 3 : 4);
                        else begin
                            cluster<=next_cluster; kind<=resume_kind; state<=ADDRESS;
                        end
                    end
                    HEADER: begin
                        if(frames==0 || (compact ? compact_size!=file_bytes :
                           (magic!=32'h31544654 || expected_size!=file_bytes)))
                            stop_read(4);
                        else begin kind<=MOVIE; state<=ADVANCE; end
                    end
                    MOVIE: if(compact && (sectors==0 || sectors>48 ||
                              (block_no+1'b1==sectors && !complete))) stop_read(4);
                    else if(compact ? block_no+1'b1==sectors : block_no==47) begin
                        publish<=~publish; state<=HOLD; block_no<=0;
                    end else begin block_no<=block_no+1'b1; state<=ADVANCE; end
                    default: stop_read(4);
                endcase
                HOLD: if(ack==publish) begin
                    if(rewind_pending || frame_no==frames-1'b1) state<=REWIND;
                    else begin frame_no<=frame_no+1'b1; state<=ADVANCE; end
                end
                REWIND: begin
                    cluster<=first_cluster; kind<=HEADER; state<=ADDRESS;
                    frame_no<=0; block_no<=0; rewind_pending<=0;
                end
                ADDRESS: begin
                    sec<=0; lba<=data_start+relative_sector; state<=ISSUE;
                    if(cluster<2 || relative_sector>=total_sectors) stop_read(4);
                end
                ADVANCE: begin
                    if(sec==spc-1'b1) begin
                        resume_kind<=kind; kind<=FAT;
                        lba<=fat_start+{11'b0,cluster[27:7]};
                    end else begin sec<=sec+1'b1; lba<=lba+1'b1; end
                    state<=ISSUE;
                end
                default: state<=HALT;
            endcase
        end
    end
endmodule

// TFT2 sector-aligned packets. First byte = sector count.
// Each token selects a repeated byte or a literal string (length minus 1).
module run_decoder(
    input wire clk,rst_n,input_valid,first, input wire [7:0] value,
    output logic [7:0] sectors, output wire stall,emit,complete,
    output logic [7:0] out_byte
);
    logic [14:0] produced;
    logic [7:0] copies, left;
    logic [2:0] gap;
    logic repeated;
    assign stall=(copies!=0 || gap!=0);
    assign emit=(copies!=0 && gap==0 && produced<24300);
    assign complete=produced==24300 && left==0 && copies==0;
    always_ff @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin
            sectors<=0; produced<=0; copies<=0; left<=0; gap<=0;
            repeated<=0; out_byte<=0;
        end else if(input_valid && first) begin
            sectors<=value; produced<=0; left<=0; copies<=0; gap<=0;
        end else if(gap!=0) gap<=gap-1'b1;
        else if(copies!=0) begin
            produced<=produced+1'b1; copies<=copies-1'b1; gap<=4;
        end else if(input_valid && produced<24300) begin
            if(left==0) begin
                repeated<=value[7]; left<={1'b0,value[6:0]}+1'b1;
            end else begin
                copies<=repeated ? left : 8'd1;
                left<=repeated ? 8'd0 : left-1'b1;
                out_byte<=value;
            end
        end
    end
endmodule
