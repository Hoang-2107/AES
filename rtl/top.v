`timescale 1ns/1ps
// top.v - Top-level cho kit Arty A7-100T (xc7a100tcsg324-1)
//   PC (Python) <== USB-UART 115200 8N1 ==> uart_rx/uart_tx <-> cmd_ctrl <-> aes_mode (enc_core + dec_core)
//
// Chan:  clk 100 MHz (E3), btn = BTN0 (D9) -> reset, uart_rxd (A9) <- PC, uart_txd (D10) -> PC
// LED :  led[0] = key_ready   led[1] = co hoat dong UART (keo dai ~84 ms)
//        led[2] = co loi 'E'  (keo dai ~84 ms)     led[3] = nhip tim ~0,75 Hz (mach dang chay)
module top #(
    parameter integer CLKS_PER_BIT = 868,          // 100 MHz / 115200
    parameter integer TIMEOUT_CLKS = 10_000_000,   // 100 ms
    parameter integer LED_STRETCH  = 23            // keo dai xung LED 2^23 chu ky
)(
    input  wire       clk,
    input  wire       btn,
    input  wire       uart_rxd,
    output wire       uart_txd,
    output wire [3:0] led
);
    // ---- Reset: dong bo hoa nut nhan, nha reset dong bo ----
    reg [2:0] rst_sync = 3'b000;
    always @(posedge clk) rst_sync <= {rst_sync[1:0], ~btn};
    wire rst_n = rst_sync[2];

    // ---- UART ----
    wire       rx_valid, frame_err, tx_valid, tx_busy;
    wire [7:0] rx_data, tx_data;
    uart_rx #(.CLKS_PER_BIT(CLKS_PER_BIT)) u_rx (.clk(clk), .rst_n(rst_n), .rxd(uart_rxd),
        .rx_valid(rx_valid), .rx_data(rx_data), .frame_err(frame_err));
    uart_tx #(.CLKS_PER_BIT(CLKS_PER_BIT)) u_tx (.clk(clk), .rst_n(rst_n),
        .tx_start(tx_valid && !tx_busy), .tx_data(tx_data), .tx_busy(tx_busy), .txd(uart_txd));

    // ---- Bo dieu khien lenh ----
    wire         key_load, iv_load, key_ready, aes_busy, err_flag;
    wire         a_in_valid, a_in_ready, a_out_valid, a_out_ready;
    wire [127:0] cfg_data, a_out_data;
    wire [2:0]   mode;
    cmd_ctrl #(.TIMEOUT_CLKS(TIMEOUT_CLKS)) u_cmd (
        .clk(clk), .rst_n(rst_n), .rx_valid(rx_valid), .rx_data(rx_data),
        .tx_valid(tx_valid), .tx_data(tx_data), .tx_ready(!tx_busy),
        .key_load(key_load), .iv_load(iv_load), .cfg_data(cfg_data), .mode(mode),
        .key_ready(key_ready), .aes_busy(aes_busy),
        .a_in_valid(a_in_valid), .a_in_ready(a_in_ready),
        .a_out_valid(a_out_valid), .a_out_ready(a_out_ready), .a_out_data(a_out_data),
        .err_flag(err_flag));

    // ---- Lop che do + 2 loi AES ----
    aes_mode u_aes (.clk(clk), .rst_n(rst_n),
        .key_load(key_load), .key_in(cfg_data), .key_ready(key_ready),
        .iv_load(iv_load), .iv_in(cfg_data), .mode(mode), .busy(aes_busy),
        .in_valid(a_in_valid), .in_ready(a_in_ready), .in_data(cfg_data),
        .out_valid(a_out_valid), .out_ready(a_out_ready), .out_data(a_out_data));

    // ---- LED ----
    reg [LED_STRETCH-1:0] act_cnt, err_cnt;
    reg [26:0]            hb;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            act_cnt <= 0; err_cnt <= 0; hb <= 0;
        end else begin
            hb <= hb + 1'b1;
            if (rx_valid || (tx_valid && !tx_busy)) act_cnt <= {LED_STRETCH{1'b1}};
            else if (act_cnt != 0)                  act_cnt <= act_cnt - 1'b1;
            if (err_flag || frame_err)              err_cnt <= {LED_STRETCH{1'b1}};
            else if (err_cnt != 0)                  err_cnt <= err_cnt - 1'b1;
        end
    end
    assign led = {hb[26], (err_cnt != 0), (act_cnt != 0), key_ready};
endmodule
