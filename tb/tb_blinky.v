`timescale 1ns/1ps
module tb_blinky;
    reg clk = 0, btn = 1;
    wire [3:0] led;
    blinky dut (.clk(clk), .btn(btn), .led(led));
    always #5 clk = ~clk;                       // 100 MHz

    reg [8*256-1:0] vcd_file;
    initial begin
        if (!$value$plusargs("vcd=%s", vcd_file)) vcd_file = "tb_blinky.vcd";
        $dumpfile(vcd_file);
        $dumpvars(0, tb_blinky);
        repeat (3) @(posedge clk);
        #1 btn = 0;                             // doi lech khoi canh clock, tranh race
        repeat (100) @(posedge clk);
        #1;
        if (dut.cnt == 27'd100) $display("PASS: cnt = %0d", dut.cnt);
        else                    $display("FAIL: cnt = %0d (mong doi 100)", dut.cnt);
        btn = 1; @(posedge clk); #1;
        if (dut.cnt == 0) $display("PASS: reset ve 0");
        else              $display("FAIL: reset khong ve 0");
        $finish;
    end
endmodule
