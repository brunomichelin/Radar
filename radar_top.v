module radar_top (
  input  wire       clk_50,
  input  wire       btn_rst,
  input  wire       btn_clr,
  input  wire [3:0] sw,
  output wire [7:0] led,
  output wire       servo_o,
  output wire       trig_o,
  input  wire       echo_i,
  output wire       vga_r,
  output wire       vga_g,
  output wire       vga_b,
  output wire       vga_hs,
  output wire       vga_vs
);

  `include "radar_pkg.vh"
  `include "radar_funcs.vh"
  
  // Sincronizadores de entradas assíncronas
  wire [5:0] raw = {sw[3], sw[1], sw[0], echo_i, btn_clr, btn_rst};
  reg  [5:0] sa = 6'd0, sb = 6'd0;

  always @(posedge clk_50) begin
    sa <= raw;
    sb <= sa;
  end

  wire rst_s     = sb[0];
  wire clr_s     = sb[1];
  wire echo_s    = sb[2];
  wire inv_s     = sb[3];
  wire hold_s    = sb[4];
  wire demo_s    = sb[5];
  wire clear_all = rst_s | clr_s;

  // Servo + controlador
  wire [6:0] angle;
  wire [6:0] servo_ang = inv_s ? (7'd90 - angle) : angle;
  wire       dir_up;
  wire       frame_tick;
  wire       m_valid;
  wire [6:0] m_angle;
  wire [7:0] m_dist;
  wire       m_hit;

  servo_pwm u_servo (
    .clk        (clk_50),
    .rst        (rst_s),
    .angle      (servo_ang),
    .pwm        (servo_o),
    .frame_tick (frame_tick)
  );

  radar_ctrl u_ctrl (
    .clk        (clk_50),
    .rst        (rst_s),
    .hold       (hold_s),
    .frame_tick (frame_tick),
    .echo       (echo_s),
    .trig       (trig_o),
    .angle      (angle),
    .dir_up     (dir_up),
    .meas_valid (m_valid),
    .meas_angle (m_angle),
    .meas_dist  (m_dist),
    .meas_hit   (m_hit)
  );

  // Modo demonstração
  wire [7:0] d_demo = 8'd50 + (sin_q(m_angle) >> 2);
  wire [7:0] p_dist = demo_s ? d_demo : m_dist;
  wire       p_hit  = demo_s ? 1'b1   : m_hit;

  reg [6:0] last_angle = 7'd0;
  reg [7:0] last_dist  = 8'd0;
  reg       last_hit   = 1'b0;
  reg       last_up    = 1'b1;

  always @(posedge clk_50) begin
    if (m_valid) begin
      last_angle <= m_angle;
      last_dist  <= p_dist;
      last_hit   <= p_hit;
      last_up    <= dir_up;
    end
  end

  assign led = last_dist;

  // Desenho dos alvos + memória de vídeo
  wire        ram_we;
  wire [15:0] ram_waddr;
  wire        ram_wdata;
  wire [15:0] ram_raddr;
  wire        ram_rdata;

  target_plot u_plot (
    .clk        (clk_50),
    .clear      (clear_all),
    .meas_valid (m_valid),
    .meas_angle (m_angle),
    .meas_dist  (p_dist),
    .meas_hit   (p_hit),
    .we         (ram_we),
    .waddr      (ram_waddr),
    .wdata      (ram_wdata)
  );

  target_ram u_ram (
    .clk   (clk_50),
    .we    (ram_we),
    .waddr (ram_waddr),
    .wdata (ram_wdata),
    .raddr (ram_raddr),
    .rdata (ram_rdata)
  );

  // VGA
  wire [9:0] vx, vy;
  wire       v_active, v_hs, v_vs;

  vga_timing u_timing (
    .clk    (clk_50),
    .x      (vx),
    .y      (vy),
    .active (v_active),
    .hs_n   (v_hs),
    .vs_n   (v_vs)
  );

  radar_video u_video (
    .clk        (clk_50),
    .x          (vx),
    .y          (vy),
    .active     (v_active),
    .hs_n_in    (v_hs),
    .vs_n_in    (v_vs),
    .beam_angle (last_angle),
    .beam_up    (last_up),
    .dist_cm    (last_dist),
    .hit        (last_hit),
    .ram_addr   (ram_raddr),
    .ram_data   (ram_rdata),
    .vga_r      (vga_r),
    .vga_g      (vga_g),
    .vga_b      (vga_b),
    .vga_hs     (vga_hs),
    .vga_vs     (vga_vs)
  );

endmodule
