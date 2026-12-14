// GMQRCode: draws a code in one quad. The texture has one pixel per module, from its top left corner (alpha 1 = dark); the shapes, colours and smooth edges are
// worked out here, so they are sharp at any size. All lengths are in modules.
#ifdef GL_ES
#ifdef GL_FRAGMENT_PRECISION_HIGH
precision highp float;
#else
precision mediump float;
#endif
#endif

varying vec2 v_vTexcoord;
varying vec4 v_vColour;

uniform vec4 u_uv;          // the sprite on its texture page: left, top, 1 / width, 1 / height
uniform vec4 u_grid;        // modules per side, quiet zone, size of a pixel, 1 = Micro QR
uniform vec4 u_shape;       // 0 square 1 rounded 2 dot, size of a module, 0.5 = fully round, corner radius of the finder patterns
uniform vec4 u_dark;        // rgb, and 1 = gradient
uniform vec4 u_dark_end;
uniform vec3 u_direction;   // of the gradient, and 1 / pixels per side of the sprite
uniform vec4 u_light;       // rgb and opacity
uniform vec4 u_finder;      // rgb, and 1 = the finder patterns have a colour of their own
uniform vec4 u_hole;        // left, top, right, bottom of the room for the logo

float module(vec2 cell)
{
    if (cell.x < -0.1 || cell.y < -0.1 || cell.x > u_grid.x - 0.9 || cell.y > u_grid.x - 0.9) return 0.0;
    if (cell.x > u_hole.x - 0.1 && cell.y > u_hole.y - 0.1 && cell.x < u_hole.z - 0.9 && cell.y < u_hole.w - 0.9) return 0.0;
    vec2 uv = (cell + 0.5) * u_direction.z;
    return step(0.5, texture2D(gm_BaseTexture, u_uv.xy + uv / u_uv.zw).a);
}

float cover(float distance_out)
{
    return clamp(0.5 - distance_out / u_grid.z, 0.0, 1.0);
}

// Distance to a square with round corners, negative inside
float box(vec2 p, float half_size, float radius)
{
    vec2 d = abs(p) - half_size + radius;
    return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - radius;
}

float finder(vec2 p)
{
    float r = u_shape.w;
    float ring = min(cover(box(p, 3.5, r)), 1.0 - cover(box(p, 2.5, max(r - 1.0, 0.0))));
    return max(ring, cover(box(p, 1.5, r * 0.43)));
}

void main()
{
    float n = u_grid.x;
    vec2 p = (v_vTexcoord - u_uv.xy) * u_uv.zw * (n + u_grid.y * 2.0) - u_grid.y;

    // The modules around this pixel. They are all read before any branch, which HLSL asks for
    vec2 cell = floor(p);
    vec2 f = p - cell - 0.5;
    vec2 s = vec2(f.x < 0.0 ? -1.0 : 1.0, f.y < 0.0 ? -1.0 : 1.0);
    float here = module(cell);
    float beside = module(cell + vec2(s.x, 0.0));
    float above = module(cell + vec2(0.0, s.y));
    float corner = module(cell + s);

    float ink;
    if (u_shape.x < 0.5)
    {
        if (u_shape.y > 0.999)
        {
            // Plain squares: how much of the pixel each of the four modules covers
            vec2 t = clamp((abs(f) - 0.5) / u_grid.z + 0.5, 0.0, 0.5);
            ink = mix(mix(here, beside, t.x), mix(above, corner, t.x), t.y);
        }
        else ink = here * cover(box(f, 0.5 * u_shape.y, 0.0));
    }
    else if (u_shape.x < 1.5)
    {
        float r = u_shape.z;
        float round_corner = length(max(abs(f) - 0.5 + r, 0.0)) - r;
        if (here > 0.5)
        {
            // Dark: the corner is round when both neighbours there are light
            ink = cover(max(beside > 0.5 ? -1.0 : abs(f.x) - 0.5, above > 0.5 ? -1.0 : abs(f.y) - 0.5));
            if (beside < 0.5 && above < 0.5) ink = cover(round_corner);
        }
        else ink = (beside > 0.5 && above > 0.5 && corner > 0.5) ? 1.0 - cover(round_corner) : 0.0; // light: an inner corner is filled
    }
    else ink = here * cover(length(f) - 0.5 * u_shape.y);

    // Finder patterns are drawn whole
    vec2 q = p - 3.5;
    if (u_grid.w < 0.5)
    {
        if (p.x > n * 0.5) q.x = p.x - n + 3.5;
        if (p.y > n * 0.5) q.y = p.y - n + 3.5;
    }
    bool is_finder = max(abs(q.x), abs(q.y)) < 4.0 && (u_grid.w > 0.5 || p.x < n * 0.5 || p.y < n * 0.5);
    if (is_finder) ink = finder(q);

    vec3 dark = u_dark.rgb;
    if (u_dark.a > 0.5) dark = mix(dark, u_dark_end.rgb, clamp(dot(p / n - 0.5, u_direction.xy) + 0.5, 0.0, 1.0));
    if (is_finder && u_finder.a > 0.5) dark = u_finder.rgb;

    float alpha = ink + u_light.a * (1.0 - ink);
    vec3 colour = (dark * ink + u_light.rgb * u_light.a * (1.0 - ink)) / max(alpha, 0.001);
    gl_FragColor = vec4(colour, alpha) * v_vColour;
}
