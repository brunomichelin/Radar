`include "radar_pkg.vh"

module target_ram (
  input  wire        clk,
  input  wire        we,
  input  wire [15:0] waddr,
  input  wire        wdata,
  input  wire [15:0] raddr,
  output reg         rdata
);

  (* ram_style = "block" *)
  reg ram [0:`RAM_DEPTH-1];

  always @(posedge clk) begin
    if (we)
      ram[waddr] <= wdata;
    rdata <= ram[raddr];
  end

endmodule
