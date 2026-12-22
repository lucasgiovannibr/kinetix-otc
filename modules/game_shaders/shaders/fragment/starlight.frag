// "Starlight": a light that crosses the outfit from time to time and a thin rim that breathes from blue to violet.
// The colours of the outfit stay as they are outside the light.
uniform float u_Time;
uniform sampler2D u_Tex0;
varying vec2 v_TexCoord;

const float PIXEL = 1.0 / 128.0; // one pixel of the sprite in the framebuffer of a 64x64 outfit

void main()
{
    vec4 col = texture2D(u_Tex0, v_TexCoord);

    if (col.a > 0.5) {
        // position across the figure, in steps of one pixel, so that the light keeps the look of the sprite
        vec2 p = floor(v_TexCoord / PIXEL) * PIXEL;
        float band = abs(p.x - p.y + 0.9 - mod(u_Time * 0.55, 2.4));
        float light = band < 0.03 ? 0.50 : band < 0.07 ? 0.24 : 0.0;
        // the dark outline takes less light than the lit parts
        float body = 0.35 + dot(col.rgb, vec3(0.299, 0.587, 0.114));
        col.rgb = min(col.rgb + vec3(0.62, 0.86, 1.0) * light * body, 1.0);
        gl_FragColor = col;
        return;
    }

    float near = texture2D(u_Tex0, v_TexCoord + vec2(PIXEL, 0.0)).a + texture2D(u_Tex0, v_TexCoord - vec2(PIXEL, 0.0)).a +
        texture2D(u_Tex0, v_TexCoord + vec2(0.0, PIXEL)).a + texture2D(u_Tex0, v_TexCoord - vec2(0.0, PIXEL)).a;
    if (near > 0.5) {
        float breath = 0.5 + 0.5 * sin(u_Time * 1.8);
        gl_FragColor = vec4(mix(vec3(0.27, 0.62, 0.95), vec3(0.66, 0.40, 0.92), breath), 0.55 + 0.25 * breath);
    } else
        gl_FragColor = col;
}
