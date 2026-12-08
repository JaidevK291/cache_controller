`timescale 1ns/1ps
module cache_test_case #(parameter WRITE_BACK=1) (input wire clk, output reg done);
    reg rst_n, req_valid, req_write;
    reg [15:0] req_addr; reg [31:0] req_wdata;
    wire req_ready, resp_valid; wire [31:0] resp_rdata;
    integer checks;
    cache_system_top #(.WRITE_BACK(WRITE_BACK),.READ_LATENCY(3),.WRITE_LATENCY(2)) dut(
        .clk(clk),.rst_n(rst_n),.req_valid(req_valid),.req_write(req_write),.req_addr(req_addr),
        .req_wdata(req_wdata),.req_ready(req_ready),.resp_valid(resp_valid),.resp_rdata(resp_rdata));
    function [31:0] initial_word; input integer word_addr; begin initial_word=(word_addr*32'h10201)+32'h5a17c3e1; end endfunction
    task check; input condition; input [8*100-1:0] label_text; begin
        if (!condition) begin $display("FAIL (%0s, WRITE_BACK=%0d)",label_text,WRITE_BACK); $fatal; end
        else begin checks=checks+1; $display("PASS (%0s, WRITE_BACK=%0d)",label_text,WRITE_BACK); end
    end endtask
    task transact; input wr; input [15:0] addr; input [31:0] wdata; output [31:0] rdata; begin
        @(negedge clk); req_valid=1; req_write=wr; req_addr=addr; req_wdata=wdata;
        while (!req_ready) @(posedge clk);
        @(posedge clk);
        @(negedge clk); req_valid=0; req_write=0;
        while (!resp_valid) @(posedge clk);
        rdata=resp_rdata; @(negedge clk);
    end endtask
    reg [31:0] got; integer misses_before;
    initial begin
        done=0; checks=0; rst_n=0; req_valid=0; req_write=0; req_addr=0; req_wdata=0;
        repeat(3) @(negedge clk); rst_n=1; repeat(2) @(posedge clk);
        check(dut.controller.state==0 && dut.controller.stat_requests==0,"1 reset behavior");
        transact(0,16'd8,0,got); check(got==initial_word(2),"2 cold read miss returns correct word");
        misses_before=dut.controller.stat_hits; transact(0,16'd8,0,got);
        check(got==initial_word(2) && dut.controller.stat_hits==misses_before+1,"3 repeated read is a hit");
        transact(1,16'd12,32'hcafe1234,got); transact(0,16'd12,0,got);
        check(got==32'hcafe1234,"4 write and read back");
        if (!WRITE_BACK) check(dut.memory.mem[3]==32'hcafe1234,"9 write-through hit updates memory immediately");
        transact(0,16'd64,0,got); transact(0,16'd128,0,got);
        check(got==initial_word(32),"5 addresses mapping to same set");
        transact(0,16'd192,0,got); check(got==initial_word(48),"6 both ways filled then replacement");
        // A (word 0), B (16), C (32) map to one set. Touch A so B is evicted first.
        transact(1,16'd0,32'hfaceb00c,got); transact(0,16'd64,0,got); transact(0,16'd0,0,got);
        transact(0,16'd128,0,got); misses_before=dut.controller.stat_misses;
        transact(0,16'd64,0,got); check(dut.controller.stat_misses==misses_before+1,"7 LRU line was evicted");
        if (WRITE_BACK) begin
            transact(0,16'd0,0,got); check(dut.memory.mem[0]==32'hfaceb00c,"8 dirty victim written back on eviction");
        end else check(dut.memory.mem[0]==32'hfaceb00c,"9 write-through miss updates memory");
        if (WRITE_BACK) check(got==32'hfaceb00c,"10 response data matches expected value");
        else check(got==initial_word(16),"10 response data matches expected value");
        // Ensure the processor-side handshake accepts no duplicate while busy and completes later.
        @(negedge clk); req_valid=1; req_addr=16'd256; req_write=0; req_wdata=0;
        @(posedge clk); @(negedge clk); req_valid=0;
        check(!req_ready,"11 controller busy during memory latency");
        while(!resp_valid) @(posedge clk);
        @(negedge clk); check(req_ready,"11 stalled request eventually completes");
        transact(1,16'd20,32'h11112222,got); transact(0,16'd20,0,got);
        check(got==32'h11112222,"12 mixed read/write sequence");
        check(dut.controller.stat_requests>=12,"summary request counter is nonzero");
        $display("SUMMARY WRITE_BACK=%0d requests=%0d hits=%0d misses=%0d hit_rate=%0.2f%% miss_rate=%0.2f%% evictions=%0d dirty_writebacks=%0d checks=%0d",
            WRITE_BACK,dut.controller.stat_requests,dut.controller.stat_hits,dut.controller.stat_misses,
            100.0*dut.controller.stat_hits/dut.controller.stat_requests,100.0*dut.controller.stat_misses/dut.controller.stat_requests,
            dut.controller.stat_evictions,dut.controller.stat_writebacks,checks);
        done=1;
    end
endmodule

module cache_controller_tb;
    reg clk=0; always #5 clk=~clk;
    wire wb_done,wt_done;
    cache_test_case #(.WRITE_BACK(1)) test_writeback(.clk(clk),.done(wb_done));
    cache_test_case #(.WRITE_BACK(0)) test_writethrough(.clk(clk),.done(wt_done));
    initial begin wait(wb_done && wt_done); $display("ALL CACHE POLICY TESTS COMPLETED"); $finish; end
    initial begin #200000; $display("FAIL: simulation watchdog expired"); $fatal; end
endmodule
