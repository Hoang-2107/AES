// =============================================================================
// Testbench   : tb_module_template
// DUT         : module_template
// Quy ước tên : tb_<tên_module>.v  -> task "Simulate" sẽ tự tìm đúng file.
// Kết quả     : in PASS/FAIL, ghi sóng ra sim/out/<tên_tb>.vcd
// =============================================================================
`timescale 1ns / 1ps
`default_nettype none

module tb_module_template;
    `include "vec.vh"

    // -------------------------------------------------------------------------
    // Tham số
    // -------------------------------------------------------------------------
    localparam integer WIDTH    = 128;
    localparam integer CLK_HALF = 5;          // 100 MHz
    localparam integer N_VEC    = 4;          // số test vector

    // -------------------------------------------------------------------------
    // Tín hiệu nối DUT
    // -------------------------------------------------------------------------
    reg              clk = 1'b0;
    reg              rst_n = 1'b0;
    reg              in_valid = 1'b0;
    reg  [WIDTH-1:0] in_data = {WIDTH{1'b0}};
    wire             out_valid;
    wire [WIDTH-1:0] out_data;

    // -------------------------------------------------------------------------
    // DUT
    // -------------------------------------------------------------------------
    module_template #(.WIDTH(WIDTH)) dut (
        .clk       (clk),
        .rst_n     (rst_n),
        .in_valid  (in_valid),
        .in_data   (in_data),
        .out_valid (out_valid),
        .out_data  (out_data)
    );

    // -------------------------------------------------------------------------
    // Clock
    // -------------------------------------------------------------------------
    always #CLK_HALF clk = ~clk;

    // -------------------------------------------------------------------------
    // Ghi sóng: đường dẫn lấy từ plusarg +vcd=... (script run.ps1 tự truyền)
    // -------------------------------------------------------------------------
    reg [8*256-1:0] vcd_file;
    initial begin
        if (!$value$plusargs("vcd=%s", vcd_file))
            vcd_file = "tb_module_template.vcd";
        $dumpfile(vcd_file);
        $dumpvars(0, tb_module_template);
    end

    // -------------------------------------------------------------------------
    // Test vector (sau này đọc từ file: `LOAD_VEC("xxx.hex", vec_in))
    // -------------------------------------------------------------------------
    reg [WIDTH-1:0] vec_in  [0:N_VEC-1];
    reg [WIDTH-1:0] vec_exp [0:N_VEC-1];

    initial begin
        vec_in[0] = 128'h00112233445566778899aabbccddeeff;
        vec_in[1] = 128'h3243f6a8885a308d313198a2e0370734;
        vec_in[2] = 128'h00000000000000000000000000000000;
        vec_in[3] = 128'hffffffffffffffffffffffffffffffff;
        // Khung mẫu: DUT chỉ trễ 1 nhịp nên kỳ vọng = đầu vào
        vec_exp[0] = vec_in[0];
        vec_exp[1] = vec_in[1];
        vec_exp[2] = vec_in[2];
        vec_exp[3] = vec_in[3];
    end

    // -------------------------------------------------------------------------
    // Đếm lỗi + task kiểm tra
    // -------------------------------------------------------------------------
    integer n_err  = 0;
    integer n_pass = 0;

    task check(input integer idx, input [WIDTH-1:0] got, input [WIDTH-1:0] exp);
        begin
            if (got !== exp) begin
                n_err = n_err + 1;
                $display("[%0t] FAIL #%0d: got=%h exp=%h", $time, idx, got, exp);
            end else begin
                n_pass = n_pass + 1;
            end
        end
    endtask

    // -------------------------------------------------------------------------
    // Kịch bản chính
    // -------------------------------------------------------------------------
    integer i;
    initial begin
        // Reset
        repeat (3) @(posedge clk);
        rst_n = 1'b1;
        @(posedge clk);

        for (i = 0; i < N_VEC; i = i + 1) begin
            // Đặt dữ liệu ở sườn xuống để tránh race với DUT
            @(negedge clk);
            in_valid = 1'b1;
            in_data  = vec_in[i];
            @(negedge clk);
            in_valid = 1'b0;
            // Chờ kết quả
            wait (out_valid === 1'b1);
            check(i, out_data, vec_exp[i]);
        end

        repeat (5) @(posedge clk);
        if (n_err == 0) $display("==== PASS: %0d/%0d vector ====", n_pass, N_VEC);
        else            $display("==== FAIL: %0d lỗi / %0d vector ====", n_err, N_VEC);
        $finish;
    end

    // Watchdog: tránh treo mô phỏng
    initial begin
        #100000;
        $display("==== TIMEOUT ====");
        $finish;
    end

endmodule

`default_nettype wire
