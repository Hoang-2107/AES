`timescale 1ns/1ps
// tb_mix_columns.v - Kiem tra aes_mix_columns (thuan + nguoc)
module tb_mix_columns;
    `include "vec.vh"
    localparam N = 100;
    reg  [383:0] vec [0:N-1];             // in | mix | inv_mix
    reg  [127:0] in;
    wire [127:0] mc, imc, back;
    integer i, err;

    aes_mix_columns #(.INV(0)) u_mc   (.in(in), .out(mc));
    aes_mix_columns #(.INV(1)) u_imc  (.in(in), .out(imc));
    aes_mix_columns #(.INV(1)) u_back (.in(mc), .out(back));   // InvMix(Mix(x)) = x

    reg [8*256-1:0] vcd_file;
    initial begin
        if (!$value$plusargs("vcd=%s", vcd_file)) vcd_file = "tb_mix_columns.vcd";
        $dumpfile(vcd_file);
        $dumpvars(0, tb_mix_columns);
    end

    initial begin
        `LOAD_VEC("mix_columns.hex", vec)
        err = 0;
        for (i = 0; i < N; i = i + 1) begin
            in = vec[i][383:256];
            #1;
            if (mc   !== vec[i][255:128]) begin err = err + 1; $display("FAIL MixColumns    #%0d: %h", i, mc);  end
            if (imc  !== vec[i][127:0])   begin err = err + 1; $display("FAIL InvMixColumns #%0d: %h", i, imc); end
            if (back !== in)              begin err = err + 1; $display("FAIL InvMix(Mix(x)) #%0d", i);       end
        end
        in = 128'h6353e08c0960e104cd70b751bacad0e7; #1;
        $display("FIPS-197 C.1 round[1].m_col = %h", mc);
        $display("                   mong doi = 5f72641557f5bc92f7be3b291db9f91a");
        in = 128'hdb135345f20a225c01010101c6c6c6c6; #1;
        $display("Cot db135345 -> %h (mong doi 8e4da1bc)", mc[127:96]);
        if (err == 0) $display("PASS: %0d vector x 3 phep kiem tra deu dung", N);
        else          $display("CO %0d LOI", err);
        $finish;
    end
endmodule
