`timescale 1ns/1ps
// tb_top.v - Kiem tra toan he thong qua chan UART, testbench dong vai PC (UART BFM)
//  CLKS_PER_BIT = 16 de mo phong nhanh (tren kit la 868)
//  1. NIST SP 800-38A: ECB F.1.1, CBC F.2.1/F.2.2, CTR F.5.1 (gui tung goi, cho tra loi)
//  2. Luong 64 khoi CTR va 64 khoi CBC giai ma gui LIEN TUC khong cho -> so voi ctr_ct.hex / pt.hex
//  3. Lenh S, lenh sai; LED key_ready
module tb_top;
    `include "vec.vh"
    localparam integer CPB = 16;
    localparam integer BIT = CPB * 10;   // ns moi bit (clk 10 ns)

    reg  clk = 0, btn = 1, pc_tx = 1;
    wire fpga_tx;
    wire [3:0] led;

    top #(.CLKS_PER_BIT(CPB), .TIMEOUT_CLKS(5000), .LED_STRETCH(4)) dut (
        .clk(clk), .btn(btn), .uart_rxd(pc_tx), .uart_txd(fpga_tx), .led(led));

    always #5 clk = ~clk;

    reg [8*256-1:0] vcd_file;
    initial begin
        if (!$value$plusargs("vcd=%s", vcd_file)) vcd_file = "tb_top.vcd";
        $dumpfile(vcd_file);
        $dumpvars(0, tb_top);
    end

    // ---------- BFM: PC gui ----------
    task pc_send(input [7:0] b);
        integer k;
        begin
            pc_tx = 0; #(BIT);
            for (k = 0; k < 8; k = k + 1) begin pc_tx = b[k]; #(BIT); end
            pc_tx = 1; #(BIT);
        end
    endtask
    task pc_send_blk(input [127:0] v);
        integer k; begin for (k = 15; k >= 0; k = k - 1) pc_send(v[8*k +: 8]); end
    endtask

    // ---------- BFM: PC nhan (luon chay) ----------
    reg [7:0] q [0:4095];
    integer   wq = 0, rq = 0;
    reg [7:0] rb;
    integer   j;
    always begin
        @(negedge fpga_tx);
        #(BIT/2);                                   // giua bit start
        if (fpga_tx == 0) begin
            for (j = 0; j < 8; j = j + 1) begin #(BIT); rb[j] = fpga_tx; end
            #(BIT);
            if (fpga_tx !== 1) $display("BFM: loi bit stop");
            q[wq] = rb; wq = wq + 1;
        end
    end

    integer err = 0;
    task get_byte(output [7:0] b);
        begin
            while (rq >= wq) #(BIT);
            b = q[rq]; rq = rq + 1;
        end
    endtask
    task expect_byte(input [7:0] e, input [8*20-1:0] what);
        reg [7:0] b;
        begin get_byte(b); if (b !== e) begin err = err + 1; $display("FAIL %0s: %h mong doi %h", what, b, e); end end
    endtask
    task get_blk(output [127:0] v);
        integer k; reg [7:0] b; begin for (k = 15; k >= 0; k = k - 1) begin get_byte(b); v[8*k +: 8] = b; end end
    endtask
    task expect_blk(input [127:0] e, input [8*20-1:0] what);
        reg [127:0] v;
        begin
            get_blk(v);
            $display("%-12s %h %0s", what, v, (v === e) ? "dung" : "SAI");
            if (v !== e) err = err + 1;
        end
    endtask

    // ---------- Lenh muc cao ----------
    task cmd_key(input [127:0] k);  begin pc_send("K"); pc_send_blk(k); expect_byte("k", "ack K"); end endtask
    task cmd_mode(input [7:0] m);   begin pc_send("M"); pc_send(m);     expect_byte("m", "ack M"); end endtask
    task cmd_iv(input [127:0] v);   begin pc_send("I"); pc_send_blk(v); expect_byte("i", "ack I"); end endtask

    localparam [127:0] NK   = 128'h2b7e151628aed2a6abf7158809cf4f3c;
    localparam [511:0] NPT  = 512'h6bc1bee22e409f96e93d7e117393172aae2d8a571e03ac9c9eb76fac45af8e5130c81c46a35ce411e5fbc1191a0a52eff69f2445df4f9b17ad2b417be66c3710;
    localparam [511:0] NCBC = 512'h7649abac8119b246cee98e9b12e9197d5086cb9b507219ee95db113a917678b273bed6b8e3c1743b7116e69e222295163ff1caa1681fac09120eca307586e1a7;
    localparam [511:0] NCTRC= 512'h874d6191b620e3261bef6864990db6ce9806f66b7970fdff8617187bb9fffdff5ae4df3edbd5d35e5b4f09020db03eab1e031dda2fbe03d1792170a0f3009cee;

    reg [127:0] m_key[0:0], m_iv[0:0], m_ctr0[0:0], m_pt[0:63], m_cbc[0:63], m_ctr[0:63];
    integer b, n, e0;
    reg [127:0] v;

    initial begin
        `LOAD_VEC("key.hex", m_key)  `LOAD_VEC("iv.hex", m_iv)
        `LOAD_VEC("ctr0.hex", m_ctr0) `LOAD_VEC("pt.hex", m_pt)
        `LOAD_VEC("cbc_ct.hex", m_cbc) `LOAD_VEC("ctr_ct.hex", m_ctr)

        #100 btn = 0;                       // nha reset
        #(BIT*2);

        // ---------- 1. NIST ----------
        $display("--- NIST SP 800-38A qua UART ---");
        cmd_key(NK);
        if (led[0] !== 1) begin err = err + 1; $display("FAIL: LED key_ready chua sang"); end
        cmd_mode(0);
        pc_send("D"); pc_send_blk(NPT[511:384]); expect_blk(128'h3ad77bb40d7a3660a89ecaf32466ef97, "ECB F.1.1");
        cmd_mode(2); cmd_iv(128'h000102030405060708090a0b0c0d0e0f);
        for (b = 3; b >= 0; b = b - 1) begin pc_send("D"); pc_send_blk(NPT[128*b +: 128]); expect_blk(NCBC[128*b +: 128], "CBC F.2.1"); end
        cmd_mode(3); cmd_iv(128'h000102030405060708090a0b0c0d0e0f);
        for (b = 3; b >= 0; b = b - 1) begin pc_send("D"); pc_send_blk(NCBC[128*b +: 128]); expect_blk(NPT[128*b +: 128], "CBC F.2.2"); end
        cmd_mode(4); cmd_iv(128'hf0f1f2f3f4f5f6f7f8f9fafbfcfdfeff);
        for (b = 3; b >= 0; b = b - 1) begin pc_send("D"); pc_send_blk(NPT[128*b +: 128]); expect_blk(NCTRC[128*b +: 128], "CTR F.5.1"); end

        // ---------- 2. Luong 64 khoi gui lien tuc ----------
        $display("--- Luong 64 khoi gui lien tuc (khong cho tra loi) ---");
        cmd_key(m_key[0]);
        cmd_mode(4); cmd_iv(m_ctr0[0]);
        e0 = err;
        fork
            for (n = 0; n < 64; n = n + 1) begin pc_send("D"); pc_send_blk(m_pt[n]); end
            for (b = 0; b < 64; b = b + 1) begin
                get_blk(v);
                if (v !== m_ctr[b]) begin err = err + 1; $display("FAIL CTR khoi %0d", b); end
            end
        join
        $display("CTR 64 khoi        : %0s", (err == e0) ? "dung" : "SAI");

        cmd_mode(3); cmd_iv(m_iv[0]);
        e0 = err;
        fork
            for (n = 0; n < 64; n = n + 1) begin pc_send("D"); pc_send_blk(m_cbc[n]); end
            for (b = 0; b < 64; b = b + 1) begin
                get_blk(v);
                if (v !== m_pt[b]) begin err = err + 1; $display("FAIL CBC giai ma khoi %0d", b); end
            end
        join
        $display("CBC giai ma 64 khoi: %0s", (err == e0) ? "dung" : "SAI");

        // ---------- 3. Lenh khac ----------
        pc_send("S"); expect_byte("S", "S"); expect_byte(8'h83, "trang thai");
        pc_send("?"); expect_byte("E", "lenh sai");

        #(BIT*20);
        if (wq != rq) begin err = err + 1; $display("FAIL: con %0d byte thua", wq - rq); end
        if (err == 0) $display("PASS: he thong qua UART dung voi NIST ECB/CBC/CTR, luong 64 khoi CTR va CBC giai ma");
        else          $display("CO %0d LOI", err);
        $finish;
    end

    initial begin #400_000_000 $display("TIMEOUT"); $finish; end
endmodule
