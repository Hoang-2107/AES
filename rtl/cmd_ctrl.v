`timescale 1ns/1ps
// cmd_ctrl.v - Bo dieu khien lenh: chuyen luong byte UART <-> lenh cho aes_mode
//
// Giao thuc (PC -> FPGA), byte dau la ma lenh ASCII:
//   'K' + 16 byte : nap khoa            -> tra 'k' khi key_ready
//   'I' + 16 byte : nap IV / bo dem      -> tra 'i'   (dong thoi bat dau luong moi)
//   'M' + 1 byte  : chon che do 0..4     -> tra 'm'   (gia tri > 4 -> 'E')
//   'D' + 16 byte : xu ly 1 khoi         -> tra 16 byte ket qua
//   'S'           : hoi trang thai       -> tra 'S', {key_ready, busy, 3'b0, mode[2:0]}
//   ma khac       :                      -> tra 'E'
//   Goi tin dang do ma khong co byte moi trong TIMEOUT_CLKS chu ky -> bo goi, tra 'E'.
// Thu tu byte: byte dau tien = bit [127:120] (giong chuoi hex doc trai sang phai).
//
// Byte tra ve duoc dua vao FIFO 64 byte; tx_valid/tx_data/tx_ready noi sang uart_tx.
module cmd_ctrl #(
    parameter integer TIMEOUT_CLKS = 10_000_000     // 100 ms o 100 MHz
)(
    input  wire         clk,
    input  wire         rst_n,
    // Tu uart_rx
    input  wire         rx_valid,
    input  wire [7:0]   rx_data,
    // Sang uart_tx
    output wire         tx_valid,
    output wire [7:0]   tx_data,
    input  wire         tx_ready,
    // Sang aes_mode
    output reg          key_load,
    output reg          iv_load,
    output reg  [127:0] cfg_data,        // khoa / IV / khoi du lieu (dung chung)
    output reg  [2:0]   mode,
    input  wire         key_ready,
    input  wire         aes_busy,
    output reg          a_in_valid,
    input  wire         a_in_ready,
    input  wire         a_out_valid,
    output wire         a_out_ready,
    input  wire [127:0] a_out_data,
    // Trang thai
    output reg          err_flag           // nhay 1 chu ky moi khi tra 'E'
);
    localparam [7:0] C_K = "K", C_I = "I", C_M = "M", C_D = "D", C_S = "S", C_E = "E";

    localparam [3:0] P_CMD   = 4'd0,  // cho ma lenh
                     P_PAY   = 4'd1,  // nhan payload
                     P_EXEC  = 4'd2,  // thi hanh
                     P_KWAIT = 4'd3,  // cho key_ready
                     P_DIN   = 4'd4,  // day khoi vao aes_mode
                     P_DOUT  = 4'd5,  // cho ket qua
                     P_RESP  = 4'd6,  // day 16 byte ket qua vao FIFO
                     P_ACK   = 4'd7,  // day 1 byte ack
                     P_ACK2  = 4'd8;  // day byte thu 2 (lenh S)

    reg [3:0]   ps;
    reg [7:0]   cmd;
    reg [4:0]   need;          // so byte payload con thieu
    reg [127:0] resp;
    reg [4:0]   rcnt;
    reg [7:0]   ack, ack2;
    reg [$clog2(TIMEOUT_CLKS+1)-1:0] tmo;

    // Giu byte RX neu den dung luc dang ban (an toan; thuc te bo thi hanh xong rat nhanh)
    reg       pend;
    reg [7:0] pbyte;
    wire      take = pend && (ps == P_CMD || ps == P_PAY);

    // ---- FIFO TX ----
    reg        f_push;
    reg  [7:0] f_din;
    wire       f_empty, f_full;
    wire [6:0] f_count;
    fifo_sync #(.WIDTH(8), .AW(6)) u_txf (
        .clk(clk), .rst_n(rst_n), .push(f_push), .din(f_din),
        .pop(tx_ready && !f_empty), .dout(tx_data), .empty(f_empty), .full(f_full), .count(f_count));
    assign tx_valid    = !f_empty;
    assign a_out_ready = (ps == P_DOUT);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ps <= P_CMD; cmd <= 8'd0; need <= 0; resp <= 0; rcnt <= 0; ack <= 0; ack2 <= 0; tmo <= 0;
            pend <= 1'b0; pbyte <= 8'd0;
            key_load <= 1'b0; iv_load <= 1'b0; cfg_data <= 128'd0; mode <= 3'd0; a_in_valid <= 1'b0;
            f_push <= 1'b0; f_din <= 8'd0; err_flag <= 1'b0;
        end else begin
            key_load <= 1'b0; iv_load <= 1'b0; f_push <= 1'b0; err_flag <= 1'b0;

            // Bo dem byte RX
            if (rx_valid)  begin pend <= 1'b1; pbyte <= rx_data; end
            else if (take) pend <= 1'b0;

            case (ps)
                P_CMD: if (take) begin
                    cmd <= pbyte; tmo <= 0;
                    case (pbyte)
                        C_K, C_I, C_D: begin need <= 5'd16; ps <= P_PAY; end
                        C_M:           begin need <= 5'd1;  ps <= P_PAY; end
                        C_S:           ps <= P_EXEC;
                        default: begin ack <= C_E; err_flag <= 1'b1; ps <= P_ACK; end
                    endcase
                end

                P_PAY: if (take) begin
                    cfg_data <= {cfg_data[119:0], pbyte};
                    tmo  <= 0;
                    need <= need - 1'b1;
                    if (need == 5'd1) ps <= P_EXEC;
                end else if (tmo == TIMEOUT_CLKS - 1) begin
                    ack <= C_E; err_flag <= 1'b1; ps <= P_ACK;     // het thoi gian
                end else tmo <= tmo + 1'b1;

                P_EXEC: if (!aes_busy) begin
                    case (cmd)
                        C_K: begin key_load <= 1'b1; ps <= P_KWAIT; rcnt <= 0; end
                        C_I: begin iv_load  <= 1'b1; ack <= "i"; ps <= P_ACK; end
                        C_M: if (cfg_data[7:0] <= 8'd4) begin
                                 mode <= cfg_data[2:0]; ack <= "m"; ps <= P_ACK;
                             end else begin
                                 ack <= C_E; err_flag <= 1'b1; ps <= P_ACK;
                             end
                        C_D: begin a_in_valid <= 1'b1; ps <= P_DIN; end
                        C_S: begin ack <= C_S; ack2 <= {key_ready, aes_busy, 3'b000, mode}; ps <= P_ACK2; end
                        default: ps <= P_CMD;
                    endcase
                end

                // key_ready cua loi giai ma xuong 0 ngay sau key_load -> doi 1 chu ky roi moi xet
                P_KWAIT: if (rcnt == 0) rcnt <= 1;
                         else if (key_ready) begin ack <= "k"; ps <= P_ACK; end

                P_DIN:  if (a_in_ready) begin a_in_valid <= 1'b0; ps <= P_DOUT; end

                P_DOUT: if (a_out_valid) begin resp <= a_out_data; rcnt <= 5'd16; ps <= P_RESP; end

                P_RESP: if (!f_full && !f_push) begin           // f_count tinh ca byte vua push
                    if (f_count < 7'd63) begin
                        f_push <= 1'b1; f_din <= resp[127:120];
                        resp   <= {resp[119:0], 8'h00};
                        rcnt   <= rcnt - 1'b1;
                        if (rcnt == 5'd1) ps <= P_CMD;
                    end
                end

                P_ACK:  if (!f_full && !f_push) begin f_push <= 1'b1; f_din <= ack; ps <= P_CMD; end
                P_ACK2: if (!f_full && !f_push) begin f_push <= 1'b1; f_din <= ack; ack <= ack2; ps <= P_ACK; end

                default: ps <= P_CMD;
            endcase
        end
    end
endmodule
