module radar_video (
  input  wire        clk,
  input  wire [9:0]  x,
  input  wire [9:0]  y,
  input  wire        active,
  input  wire        hs_n_in,
  input  wire        vs_n_in,
  input  wire [6:0]  beam_angle,
  input  wire        beam_up,
  input  wire [7:0]  dist_cm,
  input  wire        hit,
  output wire [15:0] ram_addr,
  input  wire        ram_data,
  output wire        vga_r,
  output wire        vga_g,
  output wire        vga_b,
  output wire        vga_hs,
  output wire        vga_vs
);

  `include "radar_pkg.vh"
  `include "radar_funcs.vh"

  localparam integer LAT_W   = 176;
  localparam integer R2_MAX  = `R_CELLS * `R_CELLS; // 22500
  localparam integer DIG_Y   = 8;
  localparam integer DIST_X0 = 12;
  localparam integer ANG_X0  = 270;

  localparam signed [9:0] P_CX0 = `CX0;
  localparam signed [9:0] P_CY0 = `CY0;

  function digit_hit;
    input [3:0] code;
    input [8:0] cx;
    input [8:0] cy;
    input integer x0;
    input integer y0;
    reg [8:0] ux;
    reg [8:0] vy;
    begin
      if (cx >= x0 && cx < x0 + 8 && cy >= y0 && cy < y0 + 14) begin
        ux = cx - x0;
        vy = cy - y0;
        digit_hit = digit_px(code, ux[2:0], vy[3:0]);
      end else begin
        digit_hit = 1'b0;
      end
    end
  endfunction

  // BCD
  wire [7:0] ang_deg = {beam_angle, 1'b0};
  wire [3:0] bd_h, bd_t, bd_u;
  wire [3:0] ba_h, ba_t, ba_u;
  reg  [3:0] cd0 = 4'b1111, cd1 = 4'b1111, cd2 = 4'b1111;
  reg  [3:0] ca0 = 4'b1111, ca1 = 4'b1111, ca2 = 4'b1111;

  bin2bcd u_bcd_dist (
    .clk(clk), .bin(dist_cm),
    .hundreds(bd_h), .tens(bd_t), .units(bd_u)
  );

  bin2bcd u_bcd_ang (
    .clk(clk), .bin(ang_deg),
    .hundreds(ba_h), .tens(ba_t), .units(ba_u)
  );

  always @(posedge clk) begin
    if (hit) begin
      cd0 <= (bd_h == 0) ? 4'b1111 : bd_h;
      cd1 <= (bd_h == 0 && bd_t == 0) ? 4'b1111 : bd_t;
      cd2 <= bd_u;
    end else begin
      cd0 <= 4'b1010;
      cd1 <= 4'b1010;
      cd2 <= 4'b1010;
    end

    ca0 <= (ba_h == 0) ? 4'b1111 : ba_h;
    ca1 <= (ba_h == 0 && ba_t == 0) ? 4'b1111 : ba_t;
    ca2 <= ba_u;
  end

  // Pipeline estágio 1
  reg        [8:0] cx1 = 0, cy1 = 0;
  reg signed [9:0] dx1 = 0, dy1 = 0;
  reg signed [9:0] bs1 = 0, bc1 = 0;
  reg              up1 = 0, act1 = 0, hs1 = 0, vs1 = 0;

  // Pipeline estágio 2
  reg        [8:0]  cx2 = 0, cy2 = 0;
  reg        [19:0] sqx2 = 0, sqy2 = 0;
  reg signed [19:0] dyc2 = 0, dxs2 = 0, dxc2 = 0, dys2 = 0;
  reg signed [19:0] a222x2 = 0, a222y2 = 0;
  reg signed [9:0]  adx2 = 0, dy2 = 0;
  reg        [15:0] addr2 = 0;
  reg               inram2 = 0, dyge0_2 = 0, dypos_2 = 0, dyzero_2 = 0, dxzero_2 = 0;
  reg               up2 = 0, act2 = 0, hs2 = 0, vs2 = 0;

  // Pipeline estágio 3
  reg        [8:0]  cx3 = 0, cy3 = 0;
  reg        [20:0] r2_3 = 0;
  reg signed [20:0] lat3 = 0, along3 = 0, c30_3 = 0, c60_3 = 0;
  reg               inram3 = 0, dyge0_3 = 0, dypos_3 = 0, dyzero_3 = 0, dxzero_3 = 0;
  reg               up3 = 0, act3 = 0, hs3 = 0, vs3 = 0;

  // Pipeline estágio 4
  reg f_grid4 = 0, f_beam4 = 0, f_tr1_4 = 0, f_tr2_4 = 0, f_tgt4 = 0;
  reg f_dist4 = 0, f_ang4 = 0, chk4 = 0, spr4 = 0;
  reg act4 = 0, hs4 = 0, vs4 = 0;

  // Pipeline estágio 5
  reg r5 = 0, g5 = 0, b5 = 0, hs5 = 0, vs5 = 0;

  // Variáveis temporárias
  reg [15:0]        dyu;
  reg               inside_v, ring_v, rad30_v, rad60_v, grid_v, updir_v;
  reg signed [20:0] behind_v;
  reg               beam_v, tr1_v, tr2_v;
  reg               vr, vg, vb;

  always @(posedge clk) begin
    // ===== Estágio 1 =====
    cx1  <= x[9:1];
    cy1  <= y[9:1];
    dx1  <= $signed({1'b0, x[9:1]}) - P_CX0;
    dy1  <= P_CY0 - $signed({1'b0, y[9:1]});
    bs1  <= sin_q(beam_angle);
    bc1  <= cos_q(beam_angle);
    up1  <= beam_up;
    act1 <= active;
    hs1  <= hs_n_in;
    vs1  <= vs_n_in;

    // ===== Estágio 2 =====
    cx2      <= cx1;
    cy2      <= cy1;
    sqx2     <= dx1 * dx1;
    sqy2     <= dy1 * dy1;
    dyc2     <= dy1 * bc1;
    dxs2     <= dx1 * bs1;
    dxc2     <= dx1 * bc1;
    dys2     <= dy1 * bs1;
    adx2     <= (dx1 < 0) ? -dx1 : dx1;
    dy2      <= dy1;
    a222x2   <= ((dx1 < 0) ? -dx1 : dx1) * 10'sd222;
    a222y2   <= dy1 * 10'sd222;
    dyge0_2  <= (dy1 >= 0);
    dypos_2  <= (dy1 > 0);
    dyzero_2 <= (dy1 == 0);
    dxzero_2 <= (dx1 == 0);

    dyu = {8'd0, dy1[7:0]};
    if ((dy1 >= 0) && (dy1 <= `RAM_ROWS - 1) && (cx1 < `RAM_COLS)) begin
      addr2  <= (dyu << 8) + (dyu << 6) + {7'd0, cx1};
      inram2 <= 1'b1;
    end else begin
      addr2  <= 16'd0;
      inram2 <= 1'b0;
    end
    up2  <= up1;
    act2 <= act1;
    hs2  <= hs1;
    vs2  <= vs1;

    // ===== Estágio 3 =====
    cx3      <= cx2;
    cy3      <= cy2;
    r2_3     <= {1'b0, sqx2} + {1'b0, sqy2};
    lat3     <= dyc2 - dxs2;
    along3   <= dxc2 + dys2;
    c30_3    <= ({{11{adx2[9]}}, adx2} <<< 7) - a222y2;
    c60_3    <= a222x2 - ({{11{dy2[9]}}, dy2} <<< 7);
    inram3   <= inram2;
    dyge0_3  <= dyge0_2;
    dypos_3  <= dypos_2;
    dyzero_3 <= dyzero_2;
    dxzero_3 <= dxzero_2;
    up3      <= up2;
    act3     <= act2;
    hs3      <= hs2;
    vs3      <= vs2;

    // ===== Estágio 4 =====
    inside_v = (r2_3 <= R2_MAX);
    ring_v   = (r2_3 >= 2401  && r2_3 < 2500)  ||
               (r2_3 >= 9801  && r2_3 < 10000) ||
               (r2_3 >= 22201 && r2_3 <= R2_MAX);
    rad30_v  = dypos_3 && inside_v && (c30_3 >= -128) && (c30_3 <= 128);
    rad60_v  = dypos_3 && inside_v && (c60_3 >= -128) && (c60_3 <= 128);
    grid_v   = (dyge0_3 && ring_v) ||
               (dyzero_3 && inside_v) ||
               (dxzero_3 && dypos_3 && inside_v) ||
               rad30_v || rad60_v;

    updir_v  = dyge0_3 && inside_v && (along3 > 0);
    behind_v = up3 ? -lat3 : lat3;

    beam_v = updir_v && (lat3 >= -LAT_W) && (lat3 <= LAT_W);
    tr1_v  = updir_v && (behind_v > 0) && ((behind_v <<< 3) <= along3);
    tr2_v  = updir_v && (behind_v > 0) && ((behind_v <<< 2) <= along3);

    f_grid4 <= grid_v;
    f_beam4 <= beam_v;
    f_tr1_4 <= tr1_v;
    f_tr2_4 <= tr2_v;
    f_tgt4  <= ram_data & inram3;
    f_dist4 <= digit_hit(cd0, cx3, cy3, DIST_X0,      DIG_Y) |
               digit_hit(cd1, cx3, cy3, DIST_X0 + 10, DIG_Y) |
               digit_hit(cd2, cx3, cy3, DIST_X0 + 20, DIG_Y);
    f_ang4  <= digit_hit(ca0, cx3, cy3, ANG_X0,      DIG_Y) |
               digit_hit(ca1, cx3, cy3, ANG_X0 + 10, DIG_Y) |
               digit_hit(ca2, cx3, cy3, ANG_X0 + 20, DIG_Y);
    chk4    <= cx3[0] ^ cy3[0];
    spr4    <= (~cx3[0]) & (~cy3[0]);
    act4    <= act3;
    hs4     <= hs3;
    vs4     <= vs3;

    // ===== Estágio 5 =====
    vr = 1'b0; vg = 1'b0; vb = 1'b0;
    if (f_grid4) vb = 1'b1;
    if ((f_tr2_4 && spr4) || (f_tr1_4 && !chk4) || f_beam4) begin
      vr = 1'b0; vg = 1'b1; vb = 1'b0;
    end
    if (f_dist4) begin
      vr = 1'b1; vg = 1'b1; vb = 1'b0;
    end
    if (f_ang4) begin
      vr = 1'b0; vg = 1'b1; vb = 1'b1;
    end
    if (f_tgt4) begin
      vr = 1'b1; vg = 1'b0; vb = 1'b0;
    end
    if (!act4) begin
      vr = 1'b0; vg = 1'b0; vb = 1'b0;
    end

    r5  <= vr;
    g5  <= vg;
    b5  <= vb;
    hs5 <= hs4;
    vs5 <= vs4;
  end

  assign ram_addr = addr2;
  assign vga_r    = r5;
  assign vga_g    = g5;
  assign vga_b    = b5;
  assign vga_hs   = hs5;
  assign vga_vs   = vs5;

endmodule
