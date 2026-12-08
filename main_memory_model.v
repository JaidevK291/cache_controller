// Behavioral word-addressed memory with deterministic initial contents and latency.
// ADDR_WIDTH/DATA_WIDTH size the interface; DEPTH bounds word addresses;
// READ_LATENCY/WRITE_LATENCY set transaction delay in clocks. req_* is accepted
// when req_ready; resp_valid pulses when the read or write has completed.
module main_memory_model #(parameter ADDR_WIDTH=16, DATA_WIDTH=32, DEPTH=256,
                           READ_LATENCY=2, WRITE_LATENCY=1) (
    input wire clk, input wire rst_n,
    input wire req_valid, input wire req_write, input wire [ADDR_WIDTH-1:0] req_addr,
    input wire [DATA_WIDTH-1:0] req_wdata, output wire req_ready,
    output reg resp_valid, output reg [DATA_WIDTH-1:0] resp_rdata
);
    reg [DATA_WIDTH-1:0] mem [0:DEPTH-1];
    reg busy; integer delay_count; reg pending_write;
    reg [ADDR_WIDTH-1:0] pending_addr; reg [DATA_WIDTH-1:0] pending_data;
    integer i;
    assign req_ready = !busy;
    initial begin
        for (i=0;i<DEPTH;i=i+1) mem[i]=(i*32'h10201)+32'h5a17c3e1;
    end
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin busy<=0; delay_count<=0; resp_valid<=0; resp_rdata<=0;
            pending_write<=0; pending_addr<=0; pending_data<=0;
        end else begin
            resp_valid<=0;
            if (!busy && req_valid) begin
                if (req_addr >= DEPTH) begin $display("ERROR: memory word address %0d out of range",req_addr); $stop; end
                busy<=1; pending_write<=req_write; pending_addr<=req_addr; pending_data<=req_wdata;
                if (req_write) delay_count<=WRITE_LATENCY; else delay_count<=READ_LATENCY;
            end else if (busy) begin
                if (delay_count>1) delay_count<=delay_count-1;
                else begin
                    busy<=0; resp_valid<=1;
                    if (pending_write) begin mem[pending_addr]<=pending_data; resp_rdata<=0; end
                    else resp_rdata<=mem[pending_addr];
                end
            end
        end
    end
endmodule
