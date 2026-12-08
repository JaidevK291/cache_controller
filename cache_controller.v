// Blocking, word-addressed CPU interface to a two-way, write-allocate cache.
// Parameters describe byte address/data widths, set and line geometry, policy,
// and derived index widths. CPU req_* is accepted when req_ready; resp_valid
// pulses with resp_rdata. mem_req_* and mem_resp_* use a single-outstanding
// word transaction handshake. WRITE_BACK=1 selects write-back, 0 write-through.
module cache_controller #(parameter ADDR_WIDTH=16, DATA_WIDTH=32, CACHE_SETS=4,
    WORDS_PER_LINE=4, WRITE_BACK=1, SET_BITS=2, WORD_BITS=2,
    TAG_WIDTH=8, BYTE_BITS=2) (
    input wire clk, input wire rst_n,
    input wire req_valid, input wire req_write, input wire [ADDR_WIDTH-1:0] req_addr,
    input wire [DATA_WIDTH-1:0] req_wdata, output wire req_ready,
    output reg resp_valid, output reg [DATA_WIDTH-1:0] resp_rdata,
    output reg mem_req_valid, output reg mem_req_write,
    output reg [ADDR_WIDTH-1:0] mem_req_addr, output reg [DATA_WIDTH-1:0] mem_req_wdata,
    input wire mem_req_ready, input wire mem_resp_valid, input wire [DATA_WIDTH-1:0] mem_resp_rdata
);
    localparam [3:0] IDLE=0, LOOKUP=1, HIT_RESPONSE=2, EVICT_DIRTY_LINE=3,
        FETCH_LINE=4, ALLOCATE_LINE=5, WRITE_RESPONSE=6, READ_RESPONSE=7,
        WB_WAIT=8, FETCH_WAIT=9, WT_WAIT=10, WT_REQ=11, WRITE_ALLOCATE=12;
    reg [3:0] state;
    reg [ADDR_WIDTH-1:0] saved_addr;
    reg saved_write; reg [DATA_WIDTH-1:0] saved_wdata;
    reg [SET_BITS-1:0] saved_set; reg [WORD_BITS-1:0] saved_word;
    reg [TAG_WIDTH-1:0] saved_tag;
    reg selected_way; reg [WORD_BITS-1:0] beat;
    reg [DATA_WIDTH-1:0] fill_response_data;
    reg hit; reg hit_way; reg [DATA_WIDTH-1:0] hit_data;
    reg victim_valid, victim_dirty, victim_way;
    reg [TAG_WIDTH-1:0] victim_tag;
    reg [DATA_WIDTH-1:0] victim_data;
    wire [TAG_WIDTH-1:0] tag0,tag1; wire valid0,valid1,dirty0,dirty1;
    wire [DATA_WIDTH-1:0] data0,data1; wire lru_victim;
    reg tag_wr_en,tag_wr_way,tag_wr_valid,tag_wr_dirty;
    reg [SET_BITS-1:0] tag_wr_set; reg [TAG_WIDTH-1:0] tag_wr_tag;
    reg data_wr_en,data_wr_way; reg [SET_BITS-1:0] data_wr_set;
    reg [WORD_BITS-1:0] data_wr_word; reg [DATA_WIDTH-1:0] data_wr_data;
    reg lru_touch; reg [SET_BITS-1:0] lru_set; reg lru_used_way;
    wire [SET_BITS-1:0] lookup_set = saved_addr >> (BYTE_BITS+WORD_BITS);
    wire [WORD_BITS-1:0] lookup_word = saved_addr >> BYTE_BITS;
    wire [TAG_WIDTH-1:0] lookup_tag = saved_addr >> (BYTE_BITS+WORD_BITS+SET_BITS);
    wire [ADDR_WIDTH-1:0] block_word_base = (saved_addr >> BYTE_BITS) & ~(WORDS_PER_LINE-1);
    wire [ADDR_WIDTH-1:0] victim_block_base = ((victim_tag << SET_BITS) | saved_set) << WORD_BITS;
    assign req_ready=(state==IDLE);
    cache_tag_array #(.SETS(CACHE_SETS),.TAG_WIDTH(TAG_WIDTH),.SET_BITS(SET_BITS)) tags(
        .clk(clk),.rst_n(rst_n),.rd_set(lookup_set),.tag0(tag0),.tag1(tag1),
        .valid0(valid0),.valid1(valid1),.dirty0(dirty0),.dirty1(dirty1),
        .wr_en(tag_wr_en),.wr_way(tag_wr_way),.wr_set(tag_wr_set),.wr_tag(tag_wr_tag),
        .wr_valid(tag_wr_valid),.wr_dirty(tag_wr_dirty));
    wire [WORD_BITS-1:0] array_rd_word = (state==EVICT_DIRTY_LINE) ? beat : lookup_word;
    cache_data_array #(.SETS(CACHE_SETS),.WORDS_PER_LINE(WORDS_PER_LINE),.DATA_WIDTH(DATA_WIDTH),
        .SET_BITS(SET_BITS),.WORD_BITS(WORD_BITS)) data_store(.clk(clk),.rst_n(rst_n),
        .rd_set(lookup_set),.rd_word(array_rd_word),.rd_data0(data0),.rd_data1(data1),
        .wr_en(data_wr_en),.wr_way(data_wr_way),.wr_set(data_wr_set),.wr_word(data_wr_word),.wr_data(data_wr_data));
    cache_replacement #(.SETS(CACHE_SETS),.SET_BITS(SET_BITS)) replacement(.clk(clk),.rst_n(rst_n),
        .rd_set(lookup_set),.victim_way(lru_victim),.touch(lru_touch),.touch_set(lru_set),.used_way(lru_used_way));
    always @* begin
        hit=0; hit_way=0; hit_data=0;
        if (valid0 && tag0==lookup_tag) begin hit=1; hit_way=0; hit_data=data0; end
        else if (valid1 && tag1==lookup_tag) begin hit=1; hit_way=1; hit_data=data1; end
        tag_wr_en=0; tag_wr_way=0; tag_wr_valid=0; tag_wr_dirty=0; tag_wr_set=saved_set; tag_wr_tag=saved_tag;
        data_wr_en=0; data_wr_way=selected_way; data_wr_set=saved_set; data_wr_word=beat; data_wr_data=mem_resp_rdata;
        lru_touch=0; lru_set=saved_set; lru_used_way=selected_way;
        mem_req_valid=0; mem_req_write=0; mem_req_addr=0; mem_req_wdata=0;
        case(state)
            EVICT_DIRTY_LINE: begin mem_req_valid=1; mem_req_write=1; mem_req_addr=victim_block_base+beat; mem_req_wdata=victim_way?data1:data0; end
            FETCH_LINE: begin mem_req_valid=1; mem_req_write=0; mem_req_addr=block_word_base+beat; end
            WT_REQ: begin mem_req_valid=1; mem_req_write=1; mem_req_addr=(saved_addr >> BYTE_BITS); mem_req_wdata=saved_wdata; end
        endcase
        if (state==ALLOCATE_LINE) begin
            data_wr_en=1; data_wr_way=selected_way; data_wr_set=saved_set;
            data_wr_word=beat; data_wr_data=mem_resp_rdata;
            if (beat==WORDS_PER_LINE-1) begin
                tag_wr_en=1; tag_wr_way=selected_way; tag_wr_set=saved_set; tag_wr_tag=saved_tag;
                tag_wr_valid=1; tag_wr_dirty=(saved_write && WRITE_BACK);
            end
        end
        if (state==HIT_RESPONSE && saved_write) begin
            data_wr_en=1; data_wr_way=hit_way; data_wr_set=saved_set; data_wr_word=saved_word; data_wr_data=saved_wdata;
            tag_wr_en=1; tag_wr_way=hit_way; tag_wr_set=saved_set; tag_wr_tag=saved_tag; tag_wr_valid=1; tag_wr_dirty=WRITE_BACK;
        end
        if (state==WRITE_ALLOCATE) begin
            data_wr_en=1; data_wr_way=selected_way; data_wr_set=saved_set;
            data_wr_word=saved_word; data_wr_data=saved_wdata;
            tag_wr_en=1; tag_wr_way=selected_way; tag_wr_set=saved_set; tag_wr_tag=saved_tag;
            tag_wr_valid=1; tag_wr_dirty=WRITE_BACK;
        end
        if (state==HIT_RESPONSE && hit) begin lru_touch=1; lru_used_way=hit_way; end
        if (state==ALLOCATE_LINE && beat==WORDS_PER_LINE-1) begin lru_touch=1; lru_used_way=selected_way; end
    end
    integer stat_requests,stat_hits,stat_misses,stat_evictions,stat_writebacks;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin state<=IDLE; saved_addr<=0; saved_write<=0; saved_wdata<=0; saved_set<=0; saved_word<=0; saved_tag<=0;
            selected_way<=0; beat<=0; victim_valid<=0; victim_dirty<=0; victim_way<=0; victim_tag<=0; victim_data<=0; fill_response_data<=0;
            resp_valid<=0; resp_rdata<=0; stat_requests<=0; stat_hits<=0; stat_misses<=0; stat_evictions<=0; stat_writebacks<=0;
        end else begin
            resp_valid<=0;
            case(state)
                IDLE: if (req_valid) begin
                    saved_addr<=req_addr; saved_write<=req_write; saved_wdata<=req_wdata;
                    saved_set<=req_addr >> (BYTE_BITS+WORD_BITS); saved_word<=req_addr >> BYTE_BITS;
                    saved_tag<=req_addr >> (BYTE_BITS+WORD_BITS+SET_BITS); state<=LOOKUP; stat_requests<=stat_requests+1;
                end
                LOOKUP: begin
                    if (hit) begin stat_hits<=stat_hits+1; state<=HIT_RESPONSE; end
                    else begin
                        stat_misses<=stat_misses+1;
                        if (!valid0) begin selected_way<=0; victim_valid<=0; victim_dirty<=0; victim_tag<=tag0; end
                        else if (!valid1) begin selected_way<=1; victim_valid<=0; victim_dirty<=0; victim_tag<=tag1; end
                        else begin selected_way<=lru_victim; victim_valid<=1;
                            if (lru_victim==0) begin victim_dirty<=dirty0; victim_tag<=tag0; end
                            else begin victim_dirty<=dirty1; victim_tag<=tag1; end
                            stat_evictions<=stat_evictions+1;
                        end
                        victim_way<=(!valid0)?0:((!valid1)?1:lru_victim); beat<=0;
                        if (valid0 && valid1 && lru_victim==0) victim_data<=data0;
                        else if (valid0 && valid1) victim_data<=data1;
                        else victim_data<=0;
                        if (WRITE_BACK && valid0 && valid1 && ((lru_victim==0 && dirty0)||(lru_victim==1 && dirty1))) begin
                            state<=EVICT_DIRTY_LINE; stat_writebacks<=stat_writebacks+1;
                        end else state<=FETCH_LINE;
                    end
                end
                HIT_RESPONSE: begin
                    if (saved_write && !WRITE_BACK) state<=WT_REQ;
                    else begin resp_valid<=1; resp_rdata<=saved_write?0:hit_data;
                        state<=saved_write?WRITE_RESPONSE:READ_RESPONSE; end
                end
                EVICT_DIRTY_LINE: if (mem_req_valid && mem_req_ready) state<=WB_WAIT;
                WB_WAIT: if (mem_resp_valid) begin
                    if (beat==WORDS_PER_LINE-1) begin beat<=0; state<=FETCH_LINE; end
                    else begin beat<=beat+1; state<=EVICT_DIRTY_LINE; end
                end
                FETCH_LINE: if (mem_req_valid && mem_req_ready) state<=FETCH_WAIT;
                FETCH_WAIT: if (mem_resp_valid) begin
                    if (beat==saved_word) fill_response_data<=mem_resp_rdata;
                    state<=ALLOCATE_LINE;
                end
                ALLOCATE_LINE: begin
                    if (beat==WORDS_PER_LINE-1) begin
                        if (saved_write) state<=WRITE_ALLOCATE;
                        else begin resp_valid<=1; resp_rdata<=(beat==saved_word)?mem_resp_rdata:fill_response_data; state<=READ_RESPONSE; end
                    end else begin beat<=beat+1; state<=FETCH_LINE; end
                end
                WRITE_ALLOCATE: begin
                    if (WRITE_BACK) begin resp_valid<=1; resp_rdata<=0; state<=WRITE_RESPONSE; end
                    else state<=WT_REQ;
                end
                WT_REQ: if (mem_req_valid && mem_req_ready) state<=WT_WAIT;
                WT_WAIT: if (mem_resp_valid) begin resp_valid<=1; resp_rdata<=0; state<=WRITE_RESPONSE; end
                WRITE_RESPONSE,READ_RESPONSE: state<=IDLE;
                default: state<=IDLE;
            endcase
        end
    end
endmodule
