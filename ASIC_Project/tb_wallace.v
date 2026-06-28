`timescale 1ns/1ps

module tb_wallace;

    reg clk;
    reg rst_n;
    reg [7:0]  a_in;
    reg [7:0]  b_in;
    wire [15:0] p_out;

    // Expected Output Pipeline to account for 3-cycle latency
    reg [15:0] exp_pipe [0:2];
    
    integer pass_count = 0;
    integer fail_count = 0;
    integer i;

    // Instantiate the DUT (Device Under Test)
    pipelined_wallace_8x8 dut (
        .clk(clk),
        .rst_n(rst_n),
        .a_in(a_in),
        .b_in(b_in),
        .p_out(p_out)
    );

    // 50 MHz Clock Generation (20ns period)
    always #10 clk = ~clk;

    // Expected Output Tracking (Updates on posedge, just like the hardware pipeline)
    always @(posedge clk) begin
        if (!rst_n) begin
            exp_pipe[0] <= 16'b0;
            exp_pipe[1] <= 16'b0;
            exp_pipe[2] <= 16'b0;
        end else begin
            exp_pipe[0] <= a_in * b_in; 
            exp_pipe[1] <= exp_pipe[0];
            exp_pipe[2] <= exp_pipe[1];
        end
    end

    // Main Test Sequence
    initial begin
        // GTKWave Dump Commands
        $dumpfile("wallace_waves.vcd");
        $dumpvars(0, tb_wallace);

        // Initialization
        clk = 0; 
        a_in = 0; 
        b_in = 0;
        
        // Active Low Sync Reset Sequence
        rst_n = 1;
        @(negedge clk) rst_n = 0;
        @(negedge clk) rst_n = 1;

        $display("--- Starting Hardware Stress Test ---");

        // STIMULUS: Driven on negative edge to respect setup/hold times
        
        // Test 1: Max values (Ripple carry stress)
        @(negedge clk); a_in = 8'hFF; b_in = 8'hFF;
        
        // Test 2: Zeros (Gating stress)
        @(negedge clk); a_in = 8'h00; b_in = 8'h00;
        
        // Test 3: Alternating bits
        @(negedge clk); a_in = 8'hAA; b_in = 8'h55;
        
        // Test 4: One hot
        @(negedge clk); a_in = 8'h01; b_in = 8'h80;

        // Random bombardment (5000 cycles)
        for (i = 0; i < 5000; i = i + 1) begin
            @(negedge clk);
            a_in = {$random} % 256;
            b_in = {$random} % 256;
        end

        // Wait 3 clock cycles to flush the final inputs through the pipeline
        repeat(3) @(posedge clk);

        $display("--- Test Complete ---");
        $display("Total Passed: %0d", pass_count);
        $display("Total Failed: %0d", fail_count);
        
        if (fail_count == 0) 
            $display("RESULT: PASS");
        else 
            $display("RESULT: FAIL");

        $finish;
    end

    // Result Checking (Triggers on the negative edge to read stable data)
    always @(negedge clk) begin
        // Only start checking after reset is de-asserted and pipeline is full
        if (rst_n && ($time > 100)) begin 
            if (p_out === exp_pipe[2]) begin
                pass_count = pass_count + 1;
            end else begin
                fail_count = fail_count + 1;
                $display("ERROR at Time %0t: A=%0d, B=%0d, Expected=%0d, Got=%0d", 
                          $time, exp_pipe[2]/exp_pipe[1], b_in, exp_pipe[2], p_out); // Approximation for log clarity
            end
        end
    end

endmodule