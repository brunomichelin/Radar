function integer sin_tab_lookup;
  input integer idx;
  begin
    case (idx)
      0:  sin_tab_lookup = 0;   1:  sin_tab_lookup = 9;   2:  sin_tab_lookup = 18;
      3:  sin_tab_lookup = 27;  4:  sin_tab_lookup = 36;  5:  sin_tab_lookup = 44;
      6:  sin_tab_lookup = 53;  7:  sin_tab_lookup = 62;  8:  sin_tab_lookup = 71;
      9:  sin_tab_lookup = 79;  10: sin_tab_lookup = 88;  11: sin_tab_lookup = 96;
      12: sin_tab_lookup = 104; 13: sin_tab_lookup = 112; 14: sin_tab_lookup = 120;
      15: sin_tab_lookup = 128; 16: sin_tab_lookup = 136; 17: sin_tab_lookup = 143;
      18: sin_tab_lookup = 150; 19: sin_tab_lookup = 158; 20: sin_tab_lookup = 165;
      21: sin_tab_lookup = 171; 22: sin_tab_lookup = 178; 23: sin_tab_lookup = 184;
      24: sin_tab_lookup = 190; 25: sin_tab_lookup = 196; 26: sin_tab_lookup = 202;
      27: sin_tab_lookup = 207; 28: sin_tab_lookup = 212; 29: sin_tab_lookup = 217;
      30: sin_tab_lookup = 222; 31: sin_tab_lookup = 226; 32: sin_tab_lookup = 230;
      33: sin_tab_lookup = 234; 34: sin_tab_lookup = 237; 35: sin_tab_lookup = 241;
      36: sin_tab_lookup = 243; 37: sin_tab_lookup = 246; 38: sin_tab_lookup = 248;
      39: sin_tab_lookup = 250; 40: sin_tab_lookup = 252; 41: sin_tab_lookup = 254;
      42: sin_tab_lookup = 255; 43: sin_tab_lookup = 255; 44: sin_tab_lookup = 256;
      45: sin_tab_lookup = 256;
      default: sin_tab_lookup = 0;
    endcase
  end
endfunction

function integer sin_q;
  input integer a;
  integer i;
  begin
    i = (a > 90) ? 90 : a;
    if (i <= 45)
      sin_q = sin_tab_lookup(i);
    else
      sin_q = sin_tab_lookup(90 - i);
  end
endfunction

function integer cos_q;
  input integer a;
  integer i;
  begin
    i = (a > 90) ? 90 : a;
    if (i <= 45)
      cos_q = sin_tab_lookup(45 - i);
    else
      cos_q = -sin_tab_lookup(i - 45);
  end
endfunction

function [6:0] seg_pattern;
  input integer code;
  begin
    case (code)
      0:       seg_pattern = 7'b1111110;
      1:       seg_pattern = 7'b0110000;
      2:       seg_pattern = 7'b1101101;
      3:       seg_pattern = 7'b1111001;
      4:       seg_pattern = 7'b0110011;
      5:       seg_pattern = 7'b1011011;
      6:       seg_pattern = 7'b1011111;
      7:       seg_pattern = 7'b1110000;
      8:       seg_pattern = 7'b1111111;
      9:       seg_pattern = 7'b1111011;
      10:      seg_pattern = 7'b0000001;
      default: seg_pattern = 7'b0000000;
    endcase
  end
endfunction

function digit_px;
  input [3:0] code;
  input [2:0] u;
  input [3:0] v;
  reg [6:0] s;
  reg r;
  begin
    s = seg_pattern(code);
    r = 1'b0;
    if (s[6] && v <= 1 && u >= 1 && u <= 6) r = 1'b1;
    if (s[5] && u >= 6 && v >= 1 && v <= 6) r = 1'b1;
    if (s[4] && u >= 6 && v >= 7 && v <= 12) r = 1'b1;
    if (s[3] && v >= 12 && v <= 13 && u >= 1 && u <= 6) r = 1'b1;
    if (s[2] && u <= 1 && v >= 7 && v <= 12) r = 1'b1;
    if (s[1] && u <= 1 && v >= 1 && v <= 6) r = 1'b1;
    if (s[0] && v >= 6 && v <= 7 && u >= 1 && u <= 6) r = 1'b1;
    digit_px = r;
  end
endfunction
