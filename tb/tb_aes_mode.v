`timescale 1ns/1ps
// tb_aes_mode.v - Kiem tra lop che do aes_mode
//  1. NIST SP 800-38A F.1 (ECB), F.2.1/F.2.2 (CBC), F.5.1/F.5.2 (CTR): 4 khoi moi che do
//  2. 64 khoi voi key.hex / iv.hex / ctr0.hex: so voi ecb_ct, cbc_ct, ctr_ct va giai nguoc ve pt
//  3. Bo dem CTR tran: bat dau tu ff..ff -> khoi 2 phai dung bo dem 00..00
//  4. Bat dau lai luong (iv_load giua chung) phai cho ket qua lap lai
//  out_ready ngau nhien de thu back-pressure.
module tb_aes_mode;
    `include "vec.vh"
    localparam ECB_ENC = 3'd0, ECB_DEC = 3'd1, CBC_ENC = 3'd2, CBC_DEC = 3'd3, CTR = 3'd4;

    reg          clk = 0, rst_n = 0;
    reg          key_load = 0, iv_load = 0;
    reg  [127:0] key_in = 0, iv_in = 0;
    reg  [2:0]   mode = 0;
    wire         key_ready, busy;
    reg          in_valid = 0;
    wire         in_ready;
    reg  [127:0] in_data = 0;
    wire         out_valid;
    reg          out_ready = 1;
    wire [127:0] out_data;

    aes_mode dut (.clk(clk), .rst_n(rst_n),
        .key_load(key_load), .key_in(key_in), .key_ready(key_ready),
        .iv_load(iv_load), .iv_in(iv_in), .mode(mode), .busy(busy),
        .in_valid(in_valid), .in_ready(in_ready), .in_data(in_data),
        .out_valid(out_valid), .out_ready(out_ready), .out_data(out_data));

    always #5 clk = ~clk;

    reg [8*256-1:0] vcd_file;
    initial begin
        if (!$value$plusargs("vcd=%s", vcd_file)) vcd_file = "tb_aes_mode.vcd";
        $dumpfile(vcd_file);
        $dumpvars(0, tb_aes_mode);
    end

    // Bo nho vector
    reg [127:0] m_key[0:0], m_iv[0:0], m_ctr0[0:0];
    reg [127:0] m_pt[0:63], m_ecb[0:63], m_cbc[0:63], m_ctr[0:63];
    reg [127:0] din[0:63], dexp[0:63], dout[0:63];
    integer err, seed, i, n_out;

    task set_key(input [127:0] k);
        begin @(negedge clk) key_in = k; key_load = 1; @(negedge clk) key_load = 0; wait (key_ready); end
    endtask
    task set_iv(input [127:0] v);
        begin @(negedge clk) iv_in = v; iv_load = 1; @(negedge clk) iv_load = 0; end
    endtask

    // Chay n khoi din[] qua che do md, luu ket qua vao dout[], so voi dexp[] neu chk = 1
    task run(input [2:0] md, input integer n, input chk, input [8*16-1:0] name);
        integer k, e0;
        begin
            @(negedge clk) mode = md;
            e0 = err; n_out = 0;
            fork
                begin
                    for (k = 0; k < n; k = k + 1) begin
                        @(negedge clk) in_data = din[k]; in_valid = 1;
                        @(posedge clk) while (!in_ready) @(posedge clk);
                    end
                    @(negedge clk) in_valid = 0;
                end
                begin
                    while (n_out < n) begin
                        @(negedge clk) out_ready = ($random(seed) & 3) != 0;
                        @(posedge clk);
                        if (out_valid && out_ready) begin
                            dout[n_out] = out_data;
                            if (chk && out_data !== dexp[n_out]) begin
                                err = err + 1;
                                $display("  FAIL %0s khoi %0d: %h, mong doi %h", name, n_out, out_data, dexp[n_out]);
                            end
                            n_out = n_out + 1;
                        end
                    end
                end
            join
            @(negedge clk) out_ready = 1;
            if (chk) $display("%-16s %0d khoi: %0s", name, n, (err == e0) ? "dung" : "SAI");
        end
    endtask

    // Nap 4 khoi NIST
    task nist4(input [511:0] a, input [511:0] b);
        begin
            din[0] = a[511:384]; din[1] = a[383:256]; din[2] = a[255:128]; din[3] = a[127:0];
            dexp[0] = b[511:384]; dexp[1] = b[383:256]; dexp[2] = b[255:128]; dexp[3] = b[127:0];
        end
    endtask

    localparam [127:0] NK   = 128'h2b7e151628aed2a6abf7158809cf4f3c;
    localparam [127:0] NIV  = 128'h000102030405060708090a0b0c0d0e0f;
    localparam [127:0] NCTR = 128'hf0f1f2f3f4f5f6f7f8f9fafbfcfdfeff;
    localparam [511:0] NPT  = 512'h6bc1bee22e409f96e93d7e117393172aae2d8a571e03ac9c9eb76fac45af8e5130c81c46a35ce411e5fbc1191a0a52eff69f2445df4f9b17ad2b417be66c3710;
    localparam [511:0] NECB = 512'h3ad77bb40d7a3660a89ecaf32466ef97f5d3d58503b9699de785895a96fdbaaf43b1cd7f598ece23881b00e3ed0306887b0c785e27e8ad3f8223207104725dd4;
    localparam [511:0] NCBC = 512'h7649abac8119b246cee98e9b12e9197d5086cb9b507219ee95db113a917678b273bed6b8e3c1743b7116e69e222295163ff1caa1681fac09120eca307586e1a7;
    localparam [511:0] NCTRC= 512'h874d6191b620e3261bef6864990db6ce9806f66b7970fdff8617187bb9fffdff5ae4df3edbd5d35e5b4f09020db03eab1e031dda2fbe03d1792170a0f3009cee;

    reg [127:0] e_ff, e_00;

    initial begin
        `LOAD_VEC("key.hex", m_key)
        `LOAD_VEC("iv.hex", m_iv)
        `LOAD_VEC("ctr0.hex", m_ctr0)
        `LOAD_VEC("pt.hex", m_pt)
        `LOAD_VEC("ecb_ct.hex", m_ecb)
        `LOAD_VEC("cbc_ct.hex", m_cbc)
        `LOAD_VEC("ctr_ct.hex", m_ctr)
        err = 0; seed = 11;
        repeat (3) @(negedge clk); rst_n = 1;

        // ---------- 1. NIST SP 800-38A ----------
        $display("--- NIST SP 800-38A ---");
        set_key(NK);
        nist4(NPT, NECB);  run(ECB_ENC, 4, 1, "F.1.1 ECB enc");
        nist4(NECB, NPT);  run(ECB_DEC, 4, 1, "F.1.2 ECB dec");
        set_iv(NIV);  nist4(NPT, NCBC);  run(CBC_ENC, 4, 1, "F.2.1 CBC enc");
        set_iv(NIV);  nist4(NCBC, NPT);  run(CBC_DEC, 4, 1, "F.2.2 CBC dec");
        set_iv(NCTR); nist4(NPT, NCTRC); run(CTR,     4, 1, "F.5.1 CTR enc");
        set_iv(NCTR); nist4(NCTRC, NPT); run(CTR,     4, 1, "F.5.2 CTR dec");

        // ---------- 2. 64 khoi ----------
        $display("--- 64 khoi (key.hex) ---");
        set_key(m_key[0]);
        for (i = 0; i < 64; i = i + 1) begin din[i] = m_pt[i]; dexp[i] = m_ecb[i]; end
        run(ECB_ENC, 64, 1, "ECB enc");
        for (i = 0; i < 64; i = i + 1) begin din[i] = m_ecb[i]; dexp[i] = m_pt[i]; end
        run(ECB_DEC, 64, 1, "ECB dec");
        set_iv(m_iv[0]);
        for (i = 0; i < 64; i = i + 1) begin din[i] = m_pt[i]; dexp[i] = m_cbc[i]; end
        run(CBC_ENC, 64, 1, "CBC enc");
        set_iv(m_iv[0]);
        for (i = 0; i < 64; i = i + 1) begin din[i] = m_cbc[i]; dexp[i] = m_pt[i]; end
        run(CBC_DEC, 64, 1, "CBC dec");
        set_iv(m_ctr0[0]);
        for (i = 0; i < 64; i = i + 1) begin din[i] = m_pt[i]; dexp[i] = m_ctr[i]; end
        run(CTR, 64, 1, "CTR enc");
        set_iv(m_ctr0[0]);
        for (i = 0; i < 64; i = i + 1) begin din[i] = m_ctr[i]; dexp[i] = m_pt[i]; end
        run(CTR, 64, 1, "CTR dec");

        // ---------- 3. Bo dem tran ff..ff -> 00..00 ----------
        $display("--- Bo dem CTR tran ---");
        din[0] = {128{1'b1}}; din[1] = 128'd0;
        run(ECB_ENC, 2, 0, "");                       // E(ff..ff), E(00..00)
        e_ff = dout[0]; e_00 = dout[1];
        set_iv({128{1'b1}});
        din[0] = 128'd0; din[1] = 128'd0; din[2] = 128'd0;
        dexp[0] = e_ff; dexp[1] = e_00; dexp[2] = 128'd0;
        run(CTR, 2, 1, "CTR tran");
        if (dut.iv !== 128'd1) begin err = err + 1; $display("  FAIL bo dem sau tran = %h", dut.iv); end

        // ---------- 4. Bat dau lai luong ----------
        $display("--- Bat dau lai luong CBC ---");
        set_iv(m_iv[0]);
        for (i = 0; i < 8; i = i + 1) begin din[i] = m_pt[i]; dexp[i] = m_cbc[i]; end
        run(CBC_ENC, 3, 1, "CBC 3 khoi dau");
        set_iv(m_iv[0]);                              // restart giua chung
        run(CBC_ENC, 8, 1, "CBC sau restart");

        if (err == 0) $display("PASS: NIST F.1/F.2/F.5, 64 khoi x 6 che do, CTR tran, restart deu dung");
        else          $display("CO %0d LOI", err);
        $finish;
    end

    initial begin #20000000 $display("TIMEOUT"); $finish; end
endmodule
