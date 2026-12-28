`timescale 1ns/1ps
// tb_cmd_ctrl.v - Kiem tra cmd_ctrl + aes_mode o muc byte (chua qua UART)
//  Gui cac goi lenh K / M / I / D / S, lenh sai, goi bi cat ngang (timeout)
//  va kiem tra cac byte tra ve. Vector: NIST SP 800-38A F.2.1 (CBC) va F.5.1 (CTR).
module tb_cmd_ctrl;
    reg          clk = 0, rst_n = 0;
    reg          rx_valid = 0;
    reg  [7:0]   rx_data = 0;
    wire         tx_valid;
    wire [7:0]   tx_data;
    wire         key_load, iv_load, key_ready, aes_busy, a_in_valid, a_in_ready, a_out_valid, a_out_ready, err_flag;
    wire [127:0] cfg_data, a_out_data;
    wire [2:0]   mode;

    cmd_ctrl #(.TIMEOUT_CLKS(200)) dut (
        .clk(clk), .rst_n(rst_n), .rx_valid(rx_valid), .rx_data(rx_data),
        .tx_valid(tx_valid), .tx_data(tx_data), .tx_ready(1'b1),
        .key_load(key_load), .iv_load(iv_load), .cfg_data(cfg_data), .mode(mode),
        .key_ready(key_ready), .aes_busy(aes_busy),
        .a_in_valid(a_in_valid), .a_in_ready(a_in_ready),
        .a_out_valid(a_out_valid), .a_out_ready(a_out_ready), .a_out_data(a_out_data),
        .err_flag(err_flag));

    aes_mode u_aes (.clk(clk), .rst_n(rst_n),
        .key_load(key_load), .key_in(cfg_data), .key_ready(key_ready),
        .iv_load(iv_load), .iv_in(cfg_data), .mode(mode), .busy(aes_busy),
        .in_valid(a_in_valid), .in_ready(a_in_ready), .in_data(cfg_data),
        .out_valid(a_out_valid), .out_ready(a_out_ready), .out_data(a_out_data));

    always #5 clk = ~clk;

    reg [8*256-1:0] vcd_file;
    initial begin
        if (!$value$plusargs("vcd=%s", vcd_file)) vcd_file = "tb_cmd_ctrl.vcd";
        $dumpfile(vcd_file);
        $dumpvars(0, tb_cmd_ctrl);
    end

    // Hang doi byte nhan duoc tu FIFO TX
    reg [7:0] rxq [0:1023];
    integer   wq = 0, rq = 0, err = 0;
    always @(posedge clk) if (tx_valid) begin rxq[wq] = tx_data; wq = wq + 1; end

    task send_byte(input [7:0] b);
        begin @(negedge clk) rx_data = b; rx_valid = 1; @(negedge clk) rx_valid = 0; repeat (20) @(negedge clk); end
    endtask
    task send_blk(input [127:0] v);
        integer k; begin for (k = 15; k >= 0; k = k - 1) send_byte(v[8*k +: 8]); end
    endtask
    task expect_byte(input [7:0] b, input [8*24-1:0] what);
        begin
            repeat (2000) if (rq >= wq) @(negedge clk);
            if (rq >= wq) begin err = err + 1; $display("FAIL %0s: khong co byte tra ve", what); end
            else begin
                if (rxq[rq] !== b) begin err = err + 1; $display("FAIL %0s: %h, mong doi %h", what, rxq[rq], b); end
                rq = rq + 1;
            end
        end
    endtask
    task expect_blk(input [127:0] v, input [8*24-1:0] what);
        integer k; reg [127:0] got;
        begin
            for (k = 15; k >= 0; k = k - 1) begin
                repeat (2000) if (rq >= wq) @(negedge clk);
                got[8*k +: 8] = rxq[rq]; rq = rq + 1;
            end
            $display("%-10s %h %0s", what, got, (got === v) ? "dung" : "SAI");
            if (got !== v) err = err + 1;
        end
    endtask

    localparam [127:0] NK = 128'h2b7e151628aed2a6abf7158809cf4f3c;
    localparam [511:0] NPT  = 512'h6bc1bee22e409f96e93d7e117393172aae2d8a571e03ac9c9eb76fac45af8e5130c81c46a35ce411e5fbc1191a0a52eff69f2445df4f9b17ad2b417be66c3710;
    localparam [511:0] NCBC = 512'h7649abac8119b246cee98e9b12e9197d5086cb9b507219ee95db113a917678b273bed6b8e3c1743b7116e69e222295163ff1caa1681fac09120eca307586e1a7;
    localparam [511:0] NCTRC= 512'h874d6191b620e3261bef6864990db6ce9806f66b7970fdff8617187bb9fffdff5ae4df3edbd5d35e5b4f09020db03eab1e031dda2fbe03d1792170a0f3009cee;
    integer b;

    initial begin
        repeat (3) @(negedge clk); rst_n = 1;

        send_byte("K"); send_blk(NK);                            expect_byte("k", "ack K");
        send_byte("M"); send_byte(8'd2);                         expect_byte("m", "ack M=2");
        send_byte("I"); send_blk(128'h000102030405060708090a0b0c0d0e0f); expect_byte("i", "ack I");
        for (b = 3; b >= 0; b = b - 1) begin
            send_byte("D"); send_blk(NPT[128*b +: 128]);         expect_blk(NCBC[128*b +: 128], "CBC enc");
        end

        send_byte("M"); send_byte(8'd4);                         expect_byte("m", "ack M=4");
        send_byte("I"); send_blk(128'hf0f1f2f3f4f5f6f7f8f9fafbfcfdfeff); expect_byte("i", "ack I");
        for (b = 3; b >= 0; b = b - 1) begin
            send_byte("D"); send_blk(NPT[128*b +: 128]);         expect_blk(NCTRC[128*b +: 128], "CTR");
        end

        send_byte("S");                                          expect_byte("S", "S");
                                                                 expect_byte(8'h84, "trang thai");
        send_byte("X");                                          expect_byte("E", "lenh sai");
        send_byte("M"); send_byte(8'd7);                         expect_byte("E", "mode 7");
        // Goi bi cat ngang: 'D' + 3 byte roi im lang -> timeout -> 'E'
        send_byte("D"); send_byte(8'h11); send_byte(8'h22); send_byte(8'h33);
        repeat (400) @(negedge clk);                             expect_byte("E", "timeout");
        // Sau timeout he thong van chay binh thuong
        send_byte("S");                                          expect_byte("S", "S lai");
                                                                 expect_byte(8'h84, "trang thai");

        repeat (50) @(negedge clk);
        if (wq != rq) begin err = err + 1; $display("FAIL: con %0d byte thua", wq - rq); end
        if (err == 0) $display("PASS: K/M/I/D/S, CBC + CTR NIST, lenh sai, mode sai, timeout deu dung");
        else          $display("CO %0d LOI", err);
        $finish;
    end
endmodule
