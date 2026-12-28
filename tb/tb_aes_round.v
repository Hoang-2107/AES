`timescale 1ns/1ps
// tb_aes_round.v - Kiem tra aes_round va aes_inv_round bang enc_trace_blk0.hex
//   trace[0] = State sau AddRoundKey vong 0, trace[r] = State sau vong r, trace[10] = ban ma
//   Ma hoa : aes_round(trace[r-1], rk[r], r==10) == trace[r]          (r = 1..10)
//   Giai ma: State truoc vong giai ma dung khoa rk[j] la SR(SB(trace[j])) (j = 0..9),
//            aes_inv_round(SR(SB(trace[j])), rk[j], j==0) == (j>0 ? SR(SB(trace[j-1])) : ban ro)
module tb_aes_round;
    `include "vec.vh"
    reg  [127:0] tr [0:10];
    reg  [127:0] rk [0:10];
    reg  [127:0] pt [0:63];

    reg  [127:0] e_in, e_key, d_in, d_key, x1, x2;
    reg          e_last, d_last;
    wire [127:0] e_out, d_out, sb1, sr1, sb2, sr2;
    integer r, j, err;

    aes_round     u_enc (.state_in(e_in), .round_key(e_key), .last(e_last), .state_out(e_out));
    aes_inv_round u_dec (.state_in(d_in), .round_key(d_key), .last(d_last), .state_out(d_out));
    // SR(SB(x)) de tinh gia tri ky vong cho chieu giai ma
    aes_sub_bytes  u_sb1 (.in(x1),  .out(sb1));
    aes_shift_rows u_sr1 (.in(sb1), .out(sr1));
    aes_sub_bytes  u_sb2 (.in(x2),  .out(sb2));
    aes_shift_rows u_sr2 (.in(sb2), .out(sr2));

    reg [8*256-1:0] vcd_file;
    initial begin
        if (!$value$plusargs("vcd=%s", vcd_file)) vcd_file = "tb_aes_round.vcd";
        $dumpfile(vcd_file);
        $dumpvars(0, tb_aes_round);
    end

    initial begin
        `LOAD_VEC("enc_trace_blk0.hex", tr)
        `LOAD_VEC("round_keys.hex", rk)
        `LOAD_VEC("pt.hex", pt)           // chi dung khoi 0
        err = 0;

        // Ma hoa
        for (r = 1; r <= 10; r = r + 1) begin
            e_in = tr[r-1]; e_key = rk[r]; e_last = (r == 10); #1;
            if (e_out !== tr[r]) begin
                err = err + 1; $display("FAIL aes_round vong %0d: %h, mong doi %h", r, e_out, tr[r]);
            end
        end
        if (tr[0] !== (pt[0] ^ rk[0])) begin err = err + 1; $display("FAIL trace[0] != pt ^ rk0"); end

        // Giai ma
        for (j = 9; j >= 0; j = j - 1) begin
            x1 = tr[j]; x2 = (j > 0) ? tr[j-1] : 128'h0; #1;
            d_in = sr1; d_key = rk[j]; d_last = (j == 0); #1;
            if (d_out !== ((j > 0) ? sr2 : pt[0])) begin
                err = err + 1; $display("FAIL aes_inv_round khoa %0d: %h", j, d_out);
            end
        end

        // FIPS-197 C.1 vong 1 de nhin bang mat
        e_in = 128'h00102030405060708090a0b0c0d0e0f0; e_key = 128'hd6aa74fdd2af72fadaa678f1d6ab76fe; e_last = 0; #1;
        $display("FIPS-197 C.1 round[2].start = %h (mong doi 89d810e8855ace682d1843d8cb128fe4)", e_out);
        if (e_out !== 128'h89d810e8855ace682d1843d8cb128fe4) err = err + 1;

        if (err == 0) $display("PASS: 10 vong ma hoa, 10 vong giai ma, FIPS-197 C.1 deu dung");
        else          $display("CO %0d LOI", err);
        $finish;
    end
endmodule
