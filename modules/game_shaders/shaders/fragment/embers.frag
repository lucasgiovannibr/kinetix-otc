// "Embers": the outfit smoulders. Small flames rise from its edge and the metal and the cloth near the feet take the
// light of the fire. The rest of the colours stays as it is.
uniform float u_Time;
uniform sampler2D u_Tex0;
varying vec2 v_TexCoord;

const float PIXEL = 1.0 / 128.0; // one pixel of the sprite in the framebuffer of a 64x64 outfit
const float UP_Y = -1.0; // the buffer is upside down: the way down on the screen

float hash(vec2 p)
{
    return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float solid(vec2 cell)
{
    return texture2D(u_Tex0, (cell + 0.5) * PIXEL).a;
}

void main()
{
    vec4 col = texture2D(u_Tex0, v_TexCoord);
    vec2 cell = floor(v_TexCoord / PIXEL);
    float tick = floor(u_Time * 9.0);

    if (col.a > 0.5) {
        // the light flickers and is stronger on the bright parts of the sprite
        float body = dot(col.rgb, vec3(0.299, 0.587, 0.114));
        float wave = 0.5 + 0.5 * sin(u_Time * 3.1 + (cell.x + cell.y) * 0.22);
        float light = floor((0.10 + 0.24 * wave) * body * 10.0 + 0.5) / 10.0;
        col.rgb = min(col.rgb + vec3(1.0, 0.42, 0.08) * light, 1.0);
        gl_FragColor = col;
        return;
    }

    // how far below this pixel the outfit is: the flames lean as everything that has height in the game
    float reach = 0.0;
    if (solid(cell + vec2(1.0, UP_Y)) > 0.5) reach = 1.0;
    else if (solid(cell + vec2(2.0, 2.0 * UP_Y)) > 0.5) reach = 2.0;
    else if (solid(cell + vec2(3.0, 3.0 * UP_Y)) > 0.5) reach = 3.0;
    else if (solid(cell + vec2(3.0, 4.0 * UP_Y)) > 0.5) reach = 4.0;

    if (reach > 0.0) {
        float column = floor((cell.x - cell.y * UP_Y) / 2.0);
        float height = 0.6 + 2.2 * hash(vec2(column, tick)) + 1.8 * hash(vec2(column + 7.0, floor(tick / 3.0)));
        if (reach <= height) {
            float heat = 1.0 - reach / (height + 1.0);
            gl_FragColor = heat > 0.62 ? vec4(1.0, 0.82, 0.32, 0.95) : heat > 0.36 ? vec4(0.96, 0.48, 0.08, 0.90) : vec4(0.70, 0.16, 0.04, 0.75);
            return;
        }
    }
    gl_FragColor = col;
}
