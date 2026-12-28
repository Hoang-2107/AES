// vec.vh - Doc file vector tu tb/vectors/ cho ca Icarus (sim/run.ps1) va Vivado xsim
//   Icarus chay tu D:\AES        -> duong dan "tb/vectors/"
//   Vivado xsim chay tu D:\AES\AES\AES.sim\sim_1\behav\xsim -> lui 5 cap ve D:\AES
//   Co the ghi de bang plusarg: +vec=D:/duong/dan/tb/vectors/
// Dung trong testbench:   `include "vec.vh"   (dat ben trong module)
//                         `LOAD_VEC("key.hex", key_mem)
// Neu file khong doc duoc (phan tu dau van la X) -> bao loi va dung mo phong,
// tranh PASS gia do so sanh X !== X.
`ifdef XILINX_SIMULATOR
  `define VEC_DEFAULT "../../../../../tb/vectors/"
`else
  `define VEC_DEFAULT "tb/vectors/"
`endif

reg [8*256-1:0] vec_dir, vec_path;

task vec_file(input [8*64-1:0] name);
    begin
        if (!$value$plusargs("vec=%s", vec_dir)) vec_dir = `VEC_DEFAULT;
        $sformat(vec_path, "%0s%0s", vec_dir, name);
    end
endtask

`define LOAD_VEC(NAME, MEM) \
    begin \
        vec_file(NAME); \
        $readmemh(vec_path, MEM); \
        if (^MEM[0] === 1'bx) begin \
            $display("LOI: khong doc duoc file vector %0s", vec_path); \
            $finish; \
        end \
    end
