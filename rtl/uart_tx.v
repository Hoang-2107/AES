`timescale 1ns/1ps
// uart_tx.v - Bo phat UART 8N1
//   tx_start (khi tx_busy = 0) + tx_data: bat dau gui 1 byte
//   tx_busy = 1 trong suot 10 bit (start + 8 data + stop)
//   Chan txd = 1 khi ranh.
module uart_tx #(
    parameter integer CLKS_PER_BIT = 868
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire       tx_start,
    input  wire [7:0] tx_data,
    output wire       tx_busy,
    output reg        txd
);
    reg [9:0] frame;                 // {stop, data[7:0], start}, gui bit 0 truoc
    reg [3:0] nbit;                  // so bit con lai
    reg [$clog2(CLKS_PER_BIT+1)-1:0] cnt;

    assign tx_busy = (nbit != 0);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            frame <= 10'h3ff; nbit <= 0; cnt <= 0; txd <= 1'b1;
        end else if (!tx_busy) begin
            txd <= 1'b1;
            if (tx_start) begin
                frame <= {1'b1, tx_data, 1'b0};
                nbit  <= 4'd10;
                cnt   <= 0;
                txd   <= 1'b0;           // bit start ra ngay
            end
        end else if (cnt == CLKS_PER_BIT - 1) begin
            cnt   <= 0;
            nbit  <= nbit - 1'b1;
            frame <= {1'b1, frame[9:1]};
            txd   <= (nbit == 4'd1) ? 1'b1 : frame[1];
        end else cnt <= cnt + 1'b1;
    end
endmodule
