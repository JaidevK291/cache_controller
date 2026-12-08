// One LRU bit per set; bit value is the least-recently-used way.
// SETS and SET_BITS define the metadata geometry. rd_set selects victim_way;
// touch/touch_set/used_way mark an access and update the set's LRU bit.
module cache_replacement #(parameter SETS=4, SET_BITS=2) (
    input wire clk, input wire rst_n, input wire [SET_BITS-1:0] rd_set,
    output wire victim_way, input wire touch, input wire [SET_BITS-1:0] touch_set,
    input wire used_way
);
    reg [SETS-1:0] lru;
    assign victim_way=lru[rd_set];
    integer i;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin for (i=0;i<SETS;i=i+1) lru[i] <= 0; end
        else if (touch) lru[touch_set] <= ~used_way;
    end
endmodule
