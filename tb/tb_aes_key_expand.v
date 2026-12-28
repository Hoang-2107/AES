`timescale 1ns/1ps
// tb_aes_key_expand.v - Kiem tra aes_key_expand (thuan) va aes_key_expand_inv (nguoc)
//  1. Tu key.hex lap 10 lan -> phai trung 11 dong cua round_keys.hex
//  2. Tu khoa vong 10 lui 10 lan -> phai trung lai cac khoa vong 9..0
//  3. FIPS-197 phu luc A.1: khoa 2b7e... -> khoa vong 1 = a0fafe17..., khoa vong 10 = d014f9a8...
module tb_aes_key_expand;
    `include "vec.vh"
    reg  [127:0] rk [0:10];
    reg  [127:0] k_in, ki_in;
    reg  [7:0]   rc, rci;
    wire [127:0] k_out, ki_out;
    integer r, err;

    aes_key_expand     u_fwd (.key_in(k_in),  .rcon(rc),  .key_out(k_out));
    aes_key_expand_inv u_inv (.key_in(ki_in), .rcon(rci), .key_out(ki_out));

    function [7:0] xtime;   input [7:0] a; xtime = {a[6:0], 1'b0} ^ (a[7] ? 8'h1b : 8'h00); endfunction
    function [7:0] ixtime;  input [7:0] a; ixtime = a[0] ? (((a ^ 8'h1b) >> 1) | 8'h80) : (a >> 1); endfunction

    reg [8*256-1:0] vcd_file;
    initial begin
        if (!$value$plusargs("vcd=%s", vcd_file)) vcd_file = "tb_aes_key_expand.vcd";
        $dumpfile(vcd_file);
        $dumpvars(0, tb_aes_key_expand);
    end

    initial begin
        `LOAD_VEC("round_keys.hex", rk)
        err = 0;

        // 1. Chieu thuan
        k_in = rk[0]; rc = 8'h01;
        for (r = 1; r <= 10; r = r + 1) begin
            #1;
            if (k_out !== rk[r]) begin
                err = err + 1; $display("FAIL thuan vong %0d: %h, mong doi %h", r, k_out, rk[r]);
            end
            k_in = k_out; rc = xtime(rc);
        end

        // 2. Chieu nguoc (rcon 36 -> 1b -> 80 -> ... -> 01)
        ki_in = rk[10]; rci = 8'h36;
        for (r = 9; r >= 0; r = r - 1) begin
            #1;
            if (ki_out !== rk[r]) begin
                err = err + 1; $display("FAIL nguoc vong %0d: %h, mong doi %h", r, ki_out, rk[r]);
            end
            ki_in = ki_out; rci = ixtime(rci);
        end

        // 3. FIPS-197 A.1
        k_in = 128'h2b7e151628aed2a6abf7158809cf4f3c; rc = 8'h01; #1;
        $display("FIPS-197 A.1 khoa vong 1  = %h (mong doi a0fafe1788542cb123a339392a6c7605)", k_out);
        if (k_out !== 128'ha0fafe1788542cb123a339392a6c7605) err = err + 1;
        for (r = 2; r <= 10; r = r + 1) begin k_in = k_out; rc = xtime(rc); #1; end
        $display("FIPS-197 A.1 khoa vong 10 = %h (mong doi d014f9a8c9ee2589e13f0cc8b6630ca6)", k_out);
        if (k_out !== 128'hd014f9a8c9ee2589e13f0cc8b6630ca6) err = err + 1;

        if (err == 0) $display("PASS: 10 khoa vong thuan, 10 khoa vong nguoc, FIPS-197 A.1 deu dung");
        else          $display("CO %0d LOI", err);
        $finish;
    end
endmodule
