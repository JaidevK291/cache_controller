// Two-way tag, valid, and dirty storage. Verilog-2001.
// Parameters: SETS is the number of sets; TAG_WIDTH is tag width; SET_BITS is
// the set-index width. rd_set selects asynchronous metadata outputs tag0/1,
// valid0/1, dirty0/1. wr_en commits the supplied metadata to wr_way/wr_set.
module cache_tag_array #(parameter SETS=4, TAG_WIDTH=8, SET_BITS=2) (
    input wire clk, input wire rst_n,
    input wire [SET_BITS-1:0] rd_set,
    output reg [TAG_WIDTH-1:0] tag0, output reg [TAG_WIDTH-1:0] tag1,
    output reg valid0, output reg valid1, output reg dirty0, output reg dirty1,
    input wire wr_en, input wire wr_way, input wire [SET_BITS-1:0] wr_set,
    input wire [TAG_WIDTH-1:0] wr_tag, input wire wr_valid, input wire wr_dirty
);
    reg [TAG_WIDTH-1:0] tags0 [0:SETS-1];
    reg [TAG_WIDTH-1:0] tags1 [0:SETS-1];
    reg valids0 [0:SETS-1]; reg valids1 [0:SETS-1];
    reg dirties0 [0:SETS-1]; reg dirties1 [0:SETS-1];
    integer i;
    always @* begin
        tag0=tags0[rd_set]; tag1=tags1[rd_set];
        valid0=valids0[rd_set]; valid1=valids1[rd_set];
        dirty0=dirties0[rd_set]; dirty1=dirties1[rd_set];
    end
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (i=0;i<SETS;i=i+1) begin
                tags0[i] <= 0; tags1[i] <= 0;
                valids0[i] <= 0; valids1[i] <= 0;
                dirties0[i] <= 0; dirties1[i] <= 0;
            end
        end else if (wr_en) begin
            if (wr_way==0) begin
                tags0[wr_set] <= wr_tag; valids0[wr_set] <= wr_valid; dirties0[wr_set] <= wr_dirty;
            end else begin
                tags1[wr_set] <= wr_tag; valids1[wr_set] <= wr_valid; dirties1[wr_set] <= wr_dirty;
            end
        end
    end
endmodule
