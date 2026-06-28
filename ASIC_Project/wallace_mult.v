module FA (
    input  wire a, b, cin,
    output wire sum, cout
);
    assign sum  = a ^ b ^ cin;
    assign cout = (a & b) | (cin & (a ^ b));
endmodule

module HA (
    input  wire a, b,
    output wire sum, cout
);
    assign sum  = a ^ b;
    assign cout = a & b;
endmodule

module pipelined_wallace_8x8 (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [7:0]  a_in,
    input  wire [7:0]  b_in,
    output reg  [15:0] p_out
);

    // STAGE 1: Partial Product Generation
    wire [15:0] pp0_w, pp1_w, pp2_w, pp3_w, pp4_w, pp5_w, pp6_w, pp7_w;
    
    assign pp0_w = {8'b0, a_in & {8{b_in[0]}}};
    assign pp1_w = {7'b0, a_in & {8{b_in[1]}}, 1'b0};
    assign pp2_w = {6'b0, a_in & {8{b_in[2]}}, 2'b0};
    assign pp3_w = {5'b0, a_in & {8{b_in[3]}}, 3'b0};
    assign pp4_w = {4'b0, a_in & {8{b_in[4]}}, 4'b0};
    assign pp5_w = {3'b0, a_in & {8{b_in[5]}}, 5'b0};
    assign pp6_w = {2'b0, a_in & {8{b_in[6]}}, 6'b0};
    assign pp7_w = {1'b0, a_in & {8{b_in[7]}}, 7'b0};

    reg [15:0] p0_r1, p1_r1, p2_r1, p3_r1, p4_r1, p5_r1, p6_r1, p7_r1;

    always @(posedge clk) begin
        if (!rst_n) begin
            p0_r1 <= 16'b0; p1_r1 <= 16'b0; p2_r1 <= 16'b0; p3_r1 <= 16'b0;
            p4_r1 <= 16'b0; p5_r1 <= 16'b0; p6_r1 <= 16'b0; p7_r1 <= 16'b0;
        end else begin
            p0_r1 <= pp0_w; p1_r1 <= pp1_w; p2_r1 <= pp2_w; p3_r1 <= pp3_w;
            p4_r1 <= pp4_w; p5_r1 <= pp5_w; p6_r1 <= pp6_w; p7_r1 <= pp7_w;
        end
    end

    // STAGE 2: Wallace Tree Reduction Level 1
    wire [15:0] s0_w, c0_w, s1_w, c1_w; 
    wire [15:0] s2_w, c2_w, s3_w, c3_w; 

    genvar i;
    generate
        for (i = 0; i < 16; i = i + 1) begin : L1_COMPRESSION
            FA fa_L1_group0 (.a(p0_r1[i]), .b(p1_r1[i]), .cin(p2_r1[i]), .sum(s0_w[i]), .cout(c0_w[i]));
            FA fa_L1_group1 (.a(p3_r1[i]), .b(p4_r1[i]), .cin(p5_r1[i]), .sum(s1_w[i]), .cout(c1_w[i]));
            
            wire c0_shifted = (i == 0) ? 1'b0 : c0_w[i-1];
            wire c1_shifted = (i == 0) ? 1'b0 : c1_w[i-1];

            FA fa_L2_group2 (.a(s0_w[i]),       .b(s1_w[i]),       .cin(p6_r1[i]), .sum(s2_w[i]), .cout(c2_w[i]));
            FA fa_L2_group3 (.a(c0_shifted),    .b(c1_shifted),    .cin(p7_r1[i]), .sum(s3_w[i]), .cout(c3_w[i]));
        end
    endgenerate

    reg [15:0] s2_r2, c2_r2, s3_r2, c3_r2;

    always @(posedge clk) begin
        if (!rst_n) begin
            s2_r2 <= 16'b0; c2_r2 <= 16'b0;
            s3_r2 <= 16'b0; c3_r2 <= 16'b0;
        end else begin
            s2_r2 <= s2_w;
            c2_r2 <= {c2_w[14:0], 1'b0}; 
            s3_r2 <= s3_w;
            c3_r2 <= {c3_w[14:0], 1'b0};
        end
    end

    // STAGE 3: Reduction Level 2 + Final Adder
    wire [15:0] s4_w, c4_w; 

    generate
        for (i = 0; i < 16; i = i + 1) begin : L2_COMPRESSION
            FA fa_L3_group4 (.a(s2_r2[i]), .b(s3_r2[i]), .cin(c2_r2[i]), .sum(s4_w[i]), .cout(c4_w[i]));
        end
    endgenerate

    wire [15:0] c4_shifted = {c4_w[14:0], 1'b0};
    wire [15:0] final_product_w = s4_w + c4_shifted + c3_r2;

    always @(posedge clk) begin
        if (!rst_n) begin
            p_out <= 16'b0;
        end else begin
            p_out <= final_product_w;
        end
    end

endmodule