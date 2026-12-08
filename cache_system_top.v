// Simulation wrapper: controller + memory interface + behavioral memory.
// Parameters configure address/data width, cache sets/line words/write policy,
// memory depth, and read/write latency. The req_* / resp_* ports are the simple
// processor-facing interface used by the testbench and example integrations.
module cache_system_top #(parameter ADDR_WIDTH=16, DATA_WIDTH=32, CACHE_SETS=4,
    WORDS_PER_LINE=4, WRITE_BACK=1, MEM_DEPTH=256, READ_LATENCY=2, WRITE_LATENCY=1) (
    input wire clk, input wire rst_n, input wire req_valid, input wire req_write,
    input wire [ADDR_WIDTH-1:0] req_addr, input wire [DATA_WIDTH-1:0] req_wdata,
    output wire req_ready, output wire resp_valid, output wire [DATA_WIDTH-1:0] resp_rdata
);
    function integer clog2; input integer value; integer v; begin v=value-1; clog2=0; while(v>0) begin clog2=clog2+1; v=v>>1; end if(clog2==0) clog2=1; end endfunction
    localparam SET_BITS=clog2(CACHE_SETS), WORD_BITS=clog2(WORDS_PER_LINE), BYTE_BITS=clog2(DATA_WIDTH/8);
    localparam TAG_WIDTH=ADDR_WIDTH-SET_BITS-WORD_BITS-BYTE_BITS;
    wire c_mem_valid,c_mem_write,c_mem_ready,c_mem_resp_valid,m_req_valid,m_req_write,m_req_ready,m_resp_valid;
    wire [ADDR_WIDTH-1:0] c_mem_addr,m_req_addr;
    wire [DATA_WIDTH-1:0] c_mem_wdata,c_mem_rdata,m_req_wdata,m_resp_rdata;
    cache_controller #(.ADDR_WIDTH(ADDR_WIDTH),.DATA_WIDTH(DATA_WIDTH),.CACHE_SETS(CACHE_SETS),
        .WORDS_PER_LINE(WORDS_PER_LINE),.WRITE_BACK(WRITE_BACK),.SET_BITS(SET_BITS),
        .WORD_BITS(WORD_BITS),.TAG_WIDTH(TAG_WIDTH),.BYTE_BITS(BYTE_BITS)) controller(
        .clk(clk),.rst_n(rst_n),.req_valid(req_valid),.req_write(req_write),.req_addr(req_addr),.req_wdata(req_wdata),
        .req_ready(req_ready),.resp_valid(resp_valid),.resp_rdata(resp_rdata),.mem_req_valid(c_mem_valid),
        .mem_req_write(c_mem_write),.mem_req_addr(c_mem_addr),.mem_req_wdata(c_mem_wdata),
        .mem_req_ready(c_mem_ready),.mem_resp_valid(c_mem_resp_valid),.mem_resp_rdata(c_mem_rdata));
    cache_memory_interface #(.ADDR_WIDTH(ADDR_WIDTH),.DATA_WIDTH(DATA_WIDTH)) memory_if(
        .clk(clk),.rst_n(rst_n),.c_req_valid(c_mem_valid),.c_req_write(c_mem_write),.c_req_addr(c_mem_addr),
        .c_req_wdata(c_mem_wdata),.c_req_ready(c_mem_ready),.c_resp_valid(c_mem_resp_valid),.c_resp_rdata(c_mem_rdata),
        .m_req_valid(m_req_valid),.m_req_write(m_req_write),.m_req_addr(m_req_addr),.m_req_wdata(m_req_wdata),
        .m_req_ready(m_req_ready),.m_resp_valid(m_resp_valid),.m_resp_rdata(m_resp_rdata));
    main_memory_model #(.ADDR_WIDTH(ADDR_WIDTH),.DATA_WIDTH(DATA_WIDTH),.DEPTH(MEM_DEPTH),
        .READ_LATENCY(READ_LATENCY),.WRITE_LATENCY(WRITE_LATENCY)) memory(
        .clk(clk),.rst_n(rst_n),.req_valid(m_req_valid),.req_write(m_req_write),.req_addr(m_req_addr),
        .req_wdata(m_req_wdata),.req_ready(m_req_ready),.resp_valid(m_resp_valid),.resp_rdata(m_resp_rdata));
endmodule
