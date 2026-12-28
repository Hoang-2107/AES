`timescale 1ns/1ps
// tb_aes_dec_core.v - Kiem tra loi giai ma aes_dec_core
//  1. FIPS-197 C.1 (khoa 000102...0f), do do tre tu luc nhan den out_valid
//  2. 64 khoi tb/vectors/ecb_ct.hex -> phai ra pt.hex (khoa key.hex),
//     dau vao gui lien tuc, dau ra bi chan (out_ready ngau nhien) de thu back-pressure
module tb_aes_dec_core;
    `include "vec.vh"
    reg          clk = 0, rst_n = 0;
    reg          key_load = 0;
    reg  [127:0] key_in = 0;
    wire         key_ready;
    reg          in_valid = 0;
    wire         in_ready;
    reg  [127:0] in_data = 0;
    wire         out_valid;
    reg          out_ready = 1;
    wire [127:0] out_data;

    aes_dec_core dut (.clk(clk), .rst_n(rst_n), .key_load(key_load), .key_in(key_in), .key_ready(key_ready),
                      .in_valid(in_valid), .in_ready(in_ready), .in_data(in_data),
                      .out_valid(out_valid), .out_ready(out_ready), .out_data(out_data));

    always #5 clk = ~clk;   // 100 MHz

    reg [8*256-1:0] vcd_file;
    initial begin
        if (!$value$plusargs("vcd=%s", vcd_file)) vcd_file = "tb_aes_dec_core.vcd";
        $dumpfile(vcd_file);
        $dumpvars(0, tb_aes_dec_core);
    end

    reg [127:0] key_mem [0:0];
    reg [127:0] vin  [0:63];
    reg [127:0] vout [0:63];
    integer i, n_in, n_out, err, t_start, t_lat, seed;

    task load_key(input [127:0] k);
        begin
            @(negedge clk) key_in = k; key_load = 1;
            @(negedge clk) key_load = 0;
            wait (key_ready);
        end
    endtask

    initial begin
        `LOAD_VEC("key.hex", key_mem)
        `LOAD_VEC("ecb_ct.hex", vin)
        `LOAD_VEC("pt.hex", vout)
        err = 0; seed = 7;
        repeat (3) @(negedge clk); rst_n = 1;

        // ---- 1. FIPS-197 C.1 ----
        load_key(128'h000102030405060708090a0b0c0d0e0f);
        @(negedge clk) in_data = 128'h69c4e0d86a7b0430d8cdb78070b4c55a; in_valid = 1;
        @(posedge clk) while (!in_ready) @(posedge clk);
        t_start = $time;
        @(negedge clk) in_valid = 0;
        @(posedge clk) while (!out_valid) @(posedge clk);
        t_lat = ($time - t_start) / 10;
        $display("C.1: %h (mong doi 00112233445566778899aabbccddeeff), do tre %0d chu ky", out_data, t_lat);
        if (out_data !== 128'h00112233445566778899aabbccddeeff) err = err + 1;
        if (t_lat != 11) begin err = err + 1; $display("FAIL: do tre phai la 11 chu ky"); end
        @(negedge clk);

        // ---- 2. 64 khoi, back-pressure ngau nhien ----
        load_key(key_mem[0]);
        n_out = 0;
        fork
            begin : gui
                for (n_in = 0; n_in < 64; n_in = n_in + 1) begin
                    @(negedge clk) in_data = vin[n_in]; in_valid = 1;
                    @(posedge clk) while (!in_ready) @(posedge clk);
                end
                @(negedge clk) in_valid = 0;
            end
            begin : nhan
                while (n_out < 64) begin
                    @(negedge clk) out_ready = ($random(seed) & 3) != 0;   // 75% san sang
                    @(posedge clk);
                    if (out_valid && out_ready) begin
                        if (out_data !== vout[n_out]) begin
                            err = err + 1; $display("FAIL khoi %0d: %h, mong doi %h", n_out, out_data, vout[n_out]);
                        end
                        n_out = n_out + 1;
                    end
                end
            end
        join

        if (err == 0) $display("PASS: C.1 + 64 khoi ecb_ct->pt dung, do tre 11 chu ky, back-pressure OK");
        else          $display("CO %0d LOI", err);
        $finish;
    end

    initial begin #2000000 $display("TIMEOUT"); $finish; end
endmodule
