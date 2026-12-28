// =============================================================================
// Module      : module_template
// Mô tả       : Khung RTL mẫu. Copy file này, đổi tên file và tên module
//               (ví dụ aes_sbox.v / module aes_sbox).
// Quy ước     : Byte 0 của khối nằm ở bit [127:120].
// =============================================================================
`timescale 1ns / 1ps
`default_nettype none

module module_template #(
    parameter integer WIDTH = 128
) (
    input  wire             clk,
    input  wire             rst_n,      // reset tích cực mức thấp
    input  wire             in_valid,
    input  wire [WIDTH-1:0] in_data,
    output reg              out_valid,
    output reg  [WIDTH-1:0] out_data
);

    // -------------------------------------------------------------------------
    // Khai báo tín hiệu nội bộ
    // -------------------------------------------------------------------------
    wire [WIDTH-1:0] next_data;

    // -------------------------------------------------------------------------
    // Logic tổ hợp (thay bằng logic thật)
    // -------------------------------------------------------------------------
    assign next_data = in_data;

    // -------------------------------------------------------------------------
    // Logic tuần tự
    // -------------------------------------------------------------------------
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            out_valid <= 1'b0;
            out_data  <= {WIDTH{1'b0}};
        end else begin
            out_valid <= in_valid;
            if (in_valid)
                out_data <= next_data;
        end
    end

endmodule

`default_nettype wire
