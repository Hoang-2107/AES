`timescale 1ns/1ps
// tb_uart.v - Kiem tra uart_tx + uart_rx noi vong (loopback)
//  1. Gui 256 byte 00..ff lien tiep qua uart_tx -> uart_rx phai nhan dung tung byte
//  2. Kiem tra do dai 1 khung = 10 bit
//  3. Tao 1 khung loi (bit stop = 0) -> frame_err = 1, khong co rx_valid
//  CLKS_PER_BIT nho (16) de mo phong nhanh; tren kit dung 868 (115200 baud @ 100 MHz)
module tb_uart;
    localparam integer CPB = 16;
    reg        clk = 0, rst_n = 0;
    reg        tx_start = 0;
    reg  [7:0] tx_data = 0;
    wire       tx_busy, txd;
    reg        inject = 0, bad_line = 1;
    wire       line = inject ? bad_line : txd;
    wire       rx_valid, frame_err;
    wire [7:0] rx_data;

    uart_tx #(.CLKS_PER_BIT(CPB)) u_tx (.clk(clk), .rst_n(rst_n), .tx_start(tx_start), .tx_data(tx_data), .tx_busy(tx_busy), .txd(txd));
    uart_rx #(.CLKS_PER_BIT(CPB)) u_rx (.clk(clk), .rst_n(rst_n), .rxd(line), .rx_valid(rx_valid), .rx_data(rx_data), .frame_err(frame_err));

    always #5 clk = ~clk;

    reg [8*256-1:0] vcd_file;
    initial begin
        if (!$value$plusargs("vcd=%s", vcd_file)) vcd_file = "tb_uart.vcd";
        $dumpfile(vcd_file);
        $dumpvars(0, tb_uart);
    end

    integer n_rx = 0, err = 0, n_ferr = 0, t0, t1, i;
    always @(posedge clk) begin
        if (rx_valid) begin
            if (rx_data !== n_rx[7:0]) begin err = err + 1; $display("FAIL byte %0d: %h", n_rx, rx_data); end
            n_rx = n_rx + 1;
        end
        if (frame_err) n_ferr = n_ferr + 1;
    end

    // Do dai khung dau tien: tu canh xuong cua txd (bit start) den khi tx_busy ve 0
    initial begin @(negedge txd); t0 = $time; @(negedge tx_busy); t1 = $time; end

    initial begin
        repeat (3) @(negedge clk); rst_n = 1;
        // 1 + 2
        for (i = 0; i < 256; i = i + 1) begin
            @(negedge clk); while (tx_busy) @(negedge clk);
            tx_data = i; tx_start = 1;
            @(negedge clk) tx_start = 0;
        end
        while (tx_busy) @(negedge clk);
        repeat (2*CPB) @(negedge clk);
        $display("Do dai khung: %0d chu ky (mong doi %0d)", (t1 - t0) / 10, 10*CPB);
        if ((t1 - t0) / 10 != 10*CPB) err = err + 1;
        $display("Nhan %0d / 256 byte", n_rx);
        if (n_rx != 256) err = err + 1;

        // 3. Khung loi: start + 8 bit 0 + stop = 0
        inject = 1; bad_line = 0;
        repeat (10*CPB) @(negedge clk);
        bad_line = 1;
        repeat (3*CPB) @(negedge clk);
        inject = 0;
        $display("Khung loi: frame_err = %0d lan, so byte nhan van = %0d", n_ferr, n_rx);
        if (n_ferr != 1 || n_rx != 256) err = err + 1;

        if (err == 0) $display("PASS: 256 byte loopback dung, khung 10 bit, phat hien loi bit stop");
        else          $display("CO %0d LOI", err);
        $finish;
    end
endmodule
