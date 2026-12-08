// Two-way data store with asynchronous read of one word in each way.
// Parameters set the number of sets, words per line, data width, and index
// widths. rd_set/rd_word select one word per way; wr_en writes wr_data to the
// selected wr_way/wr_set/wr_word on the rising clock edge. rst_n clears storage.
module cache_data_array #(parameter SETS=4, WORDS_PER_LINE=4, DATA_WIDTH=32,
                          SET_BITS=2, WORD_BITS=2) (
    input wire clk, input wire rst_n,
    input wire [SET_BITS-1:0] rd_set, input wire [WORD_BITS-1:0] rd_word,
    output wire [DATA_WIDTH-1:0] rd_data0, output wire [DATA_WIDTH-1:0] rd_data1,
    input wire wr_en, input wire wr_way, input wire [SET_BITS-1:0] wr_set,
    input wire [WORD_BITS-1:0] wr_word, input wire [DATA_WIDTH-1:0] wr_data
);
    localparam TOTAL_WORDS=2*SETS*WORDS_PER_LINE;
    reg [DATA_WIDTH-1:0] data [0:TOTAL_WORDS-1];
    integer i;
    wire [SET_BITS+WORD_BITS:0] index0 = {1'b0,rd_set,rd_word};
    wire [SET_BITS+WORD_BITS:0] index1 = {1'b1,rd_set,rd_word};
    wire [SET_BITS+WORD_BITS:0] wr_index = {wr_way,wr_set,wr_word};
    assign rd_data0=data[index0]; assign rd_data1=data[index1];
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin for (i=0;i<TOTAL_WORDS;i=i+1) data[i] <= 0; end
        else if (wr_en) data[wr_index] <= wr_data;
    end
endmodule
