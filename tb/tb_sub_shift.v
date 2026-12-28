`timescale 1ns/1ps
// tb_sub_shift.v - Kiem tra aes_sub_bytes (thuan + nguoc) va aes_shift_rows (thuan + nguoc)
module tb_sub_shift;
    `include "vec.vh"
    localparam N = 100;
    reg  [511:0] vec [0:N-1];             // in | sub | shift | inv_shift
    reg  [127:0] in;
    wire [127:0] sb, isb, sr, isr;
    integer i, err;

    aes_sub_bytes  #(.INV(0)) u_sb  (.in(in), .out(sb));
    aes_sub_bytes  #(.INV(1)) u_isb (.in(sb), .out(isb));   // InvSubBytes(SubBytes(x)) = x
    aes_shift_rows #(.INV(0)) u_sr  (.in(in), .out(sr));
    aes_shift_rows #(.INV(1)) u_isr (.in(in), .out(isr));

    reg [8*256-1:0] vcd_file;
    initial begin
        if (!$value$plusargs("vcd=%s", vcd_file)) vcd_file = "tb_sub_shift.vcd";
        $dumpfile(vcd_file);
        $dumpvars(0, tb_sub_shift);
    end

    initial begin
        `LOAD_VEC("sub_shift.hex", vec)
        err = 0;
        for (i = 0; i < N; i = i + 1) begin
            in = vec[i][511:384];
            #1;
            if (sb  !== vec[i][383:256]) begin err = err + 1; $display("FAIL SubBytes   #%0d: %h", i, sb);  end
            if (isb !== in)              begin err = err + 1; $display("FAIL InvSubBytes #%0d: %h", i, isb); end
            if (sr  !== vec[i][255:128]) begin err = err + 1; $display("FAIL ShiftRows  #%0d: %h", i, sr);  end
            if (isr !== vec[i][127:0])   begin err = err + 1; $display("FAIL InvShiftRows #%0d: %h", i, isr); end
            if (i == 0) begin
                $display("FIPS-197 C.1 round[1]:");
                $display("  start = %h", in);
                $display("  s_box = %h (mong doi 63cab7040953d051cd60e0e7ba70e18c)", sb);
            end
        end
        // ShiftRows(SubBytes(x)) cho vong 1 cua C.1
        in = 128'h63cab7040953d051cd60e0e7ba70e18c; #1;
        $display("  s_row = %h (mong doi 6353e08c0960e104cd70b751bacad0e7)", sr);
        if (sr !== 128'h6353e08c0960e104cd70b751bacad0e7) err = err + 1;
        if (err == 0) $display("PASS: %0d vector x 4 phep kiem tra deu dung", N);
        else          $display("CO %0d LOI", err);
        $finish;
    end
endmodule
