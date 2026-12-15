// HD Mode (project feature): contour filter for the enlarged map. The colours of the sprites never change.
// Loaded by MapView::loadHDShader; analysis in docs/funcionalidades/modo-hd/analise.md.
uniform sampler2D u_Tex0;
uniform float u_Opacity;
varying vec2 v_TexCoord;
const float EDGE_MIN = 0.25; // contrast a contour needs to be smoothed: below it the texture keeps its pixels
const float STRENGTH = 0.6; // 0 = square pixels, 1 = fully smooth contour
uniform vec2 u_MapTextureSize; // size of the map before the window stretches it
uniform vec2 u_MapTexelStep;   // map pixels per window pixel
vec3 px(vec2 t) { return texture2D(u_Tex0, (t + 0.5) / u_MapTextureSize).rgb; }
float d(vec3 a, vec3 b) {
  vec3 c = a - b; float y = dot(c, vec3(0.299, 0.587, 0.114));
  return abs(y) + 0.35 * (abs(c.b - y) + abs(c.r - y));
}
// cuts the corners of the pixel staircase along the detected contour, at 45, 26 and 63 degrees
vec3 hd(vec2 p, float aa) {
  vec2 t = floor(p); vec2 f = p - t - 0.5; vec3 E = px(t); vec3 res = E;
  vec2 X = vec2(1.0, 0.0), Y = vec2(0.0, 1.0);
  for (int r = 0; r < 4; r++) {
    float u = dot(f, X), v = dot(f, Y);
    if (u + v > 0.0) {
      vec3 B = px(t - Y), C = px(t + X - Y), D = px(t - X), F = px(t + X), G = px(t - X + Y), H = px(t + Y), I = px(t + X + Y);
      vec3 F4 = px(t + 2.0 * X), I4 = px(t + 2.0 * X + Y), H5 = px(t + 2.0 * Y), I5 = px(t + X + 2.0 * Y);
      float w1 = d(E, C) + d(E, G) + d(I, H5) + d(I, F4) + 4.0 * d(H, F);
      float w2 = d(H, D) + d(H, I5) + d(F, I4) + d(F, B) + 4.0 * d(E, I);
      float ef = d(E, F), eh = d(E, H);
      if (w1 < w2 && min(ef, eh) > EDGE_MIN) {
        vec3 N = ef <= eh ? F : H;
        float line = u + v - 0.5; // 45 degrees
        float fg = d(F, G), hc = d(H, C);
        if (2.0 * fg <= hc && d(E, G) > 0.04 && d(D, G) > 0.04) line = max(line, (0.5 * u + v - 0.25) );
        if (fg >= 2.0 * hc && d(E, C) > 0.04 && d(B, C) > 0.04) line = max(line, (u + 0.5 * v - 0.25) );
        res = mix(res, N, STRENGTH * smoothstep(-aa, aa, line));
      }
    }
    vec2 nx = Y; Y = -X; X = nx;
  }
  return res;
}
void main() {
  vec3 c;
  if (max(u_MapTexelStep.x, u_MapTexelStep.y) < 0.95) {
    vec2 p = v_TexCoord * u_MapTextureSize; vec2 e = u_MapTexelStep * 0.25; float aa = u_MapTexelStep.x * 0.5;
    c = 0.25 * (hd(p + e, aa) + hd(p - e, aa) + hd(p + vec2(e.x, -e.y), aa) + hd(p + vec2(-e.x, e.y), aa));
  } else { // zoomed out: nothing is enlarged
    c = texture2D(u_Tex0, v_TexCoord).rgb;
  }
  gl_FragColor = vec4(c, u_Opacity);
}
