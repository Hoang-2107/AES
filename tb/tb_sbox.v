`timescale 1ns/1ps
// tb_sbox.v - Kiem tra du 256 gia tri cua aes_sbox va aes_inv_sbox
module tb_sbox;
    `include "vec.vh"
    reg  [7:0] in;
    wire [7:0] out, inv_out, back;
    reg  [7:0] exp_sbox [0:255];
    reg  [7:0] exp_inv  [0:255];
    integer i, err;

    aes_sbox     u_sbox (.in(in),  .out(out));
    aes_inv_sbox u_inv  (.in(in),  .out(inv_out));
    aes_inv_sbox u_back (.in(out), .out(back));     // inv_sbox(sbox(x)) phai = x

    reg [8*256-1:0] vcd_file;
    initial begin
        if (!$value$plusargs("vcd=%s", vcd_file)) vcd_file = "tb_sbox.vcd";
        $dumpfile(vcd_file);
        $dumpvars(0, tb_sbox);
    end

    initial begin
        `LOAD_VEC("sbox.hex", exp_sbox)
        `LOAD_VEC("inv_sbox.hex", exp_inv)
        err = 0;
        for (i = 0; i < 256; i = i + 1) begin
            in = i[7:0];
            #1;
            if (out !== exp_sbox[i]) begin
                $display("FAIL sbox[%02h] = %02h, mong doi %02h", in, out, exp_sbox[i]); err = err + 1;
            end
            if (inv_out !== exp_inv[i]) begin
                $display("FAIL inv_sbox[%02h] = %02h, mong doi %02h", in, inv_out, exp_inv[i]); err = err + 1;
            end
            if (back !== in) begin
                $display("FAIL inv_sbox(sbox(%02h)) = %02h", in, back); err = err + 1;
            end
        end
        // Mot vai gia tri tu FIPS-197 de nhin bang mat
        in = 8'h00; #1 $display("sbox(00) = %02h (mong doi 63)", out);
        in = 8'h53; #1 $display("sbox(53) = %02h (mong doi ed)", out);
        if (err == 0) $display("PASS: ca 256 gia tri dung (sbox, inv_sbox, nghich dao)");
        else          $display("CO %0d LOI", err);
        $finish;
    end
endmodule
