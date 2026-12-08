// Thin, technology-independent request/response connection to the memory model.
// ADDR_WIDTH and DATA_WIDTH size the word-address/data channels. c_req_* are
// driven by the cache; c_req_ready/c_resp_* return memory status/data. The
// m_req_* and m_resp_* ports connect directly to a memory implementation.
module cache_memory_interface #(parameter ADDR_WIDTH=16, DATA_WIDTH=32) (
    input wire clk, input wire rst_n,
    input wire c_req_valid, input wire c_req_write,
    input wire [ADDR_WIDTH-1:0] c_req_addr, input wire [DATA_WIDTH-1:0] c_req_wdata,
    output wire c_req_ready, output wire c_resp_valid, output wire [DATA_WIDTH-1:0] c_resp_rdata,
    output wire m_req_valid, output wire m_req_write,
    output wire [ADDR_WIDTH-1:0] m_req_addr, output wire [DATA_WIDTH-1:0] m_req_wdata,
    input wire m_req_ready, input wire m_resp_valid, input wire [DATA_WIDTH-1:0] m_resp_rdata
);
    assign m_req_valid=c_req_valid; assign m_req_write=c_req_write;
    assign m_req_addr=c_req_addr; assign m_req_wdata=c_req_wdata;
    assign c_req_ready=m_req_ready; assign c_resp_valid=m_resp_valid;
    assign c_resp_rdata=m_resp_rdata;
endmodule
