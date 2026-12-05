// Slice of the Wheel of Destiny: the image only gives the shape (its alpha); the colour is the image-color of the
// widget. Drawn with image-blend-add, so the result is "backdrop + colour * alpha", as in the official planner
// (canvas "lighter").
uniform sampler2D u_Tex0;
uniform vec4 u_Color;
uniform float u_Opacity;
varying vec2 v_TexCoord;

void main()
{
  gl_FragColor = vec4(u_Color.rgb, texture2D(u_Tex0, v_TexCoord).a * u_Color.a * u_Opacity);
}
