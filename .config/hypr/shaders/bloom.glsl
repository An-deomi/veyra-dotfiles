#version 300 es
precision highp float;
in vec2 v_texcoord;
uniform sampler2D tex;
out vec4 fragColor;

// Subtle soft halation / pastel bloom shader for Hyprland.
void main() {
    vec4 center = texture(tex, v_texcoord);
    vec2 r1 = vec2(0.0020, 0.0020);
    vec2 r2 = vec2(0.0032, 0.0032);

    vec3 glow = vec3(0.0);
    vec2 offsets[8] = vec2[8](
        vec2( r1.x,  0.0),  vec2(-r1.x,  0.0),
        vec2( 0.0,   r1.y), vec2( 0.0,  -r1.y),
        vec2( r2.x,  r2.y), vec2(-r2.x,  r2.y),
        vec2( r2.x, -r2.y), vec2(-r2.x, -r2.y)
    );

    for (int i = 0; i < 8; i++) {
        vec3 s = texture(tex, clamp(v_texcoord + offsets[i], vec2(0.001), vec2(0.999))).rgb;
        float l = dot(s, vec3(0.2126, 0.7152, 0.0722));
        glow += s * smoothstep(0.58, 1.0, l);
    }
    glow *= 0.125;

    // Micro-vibrance + dreamy highlight halation
    float luma = dot(center.rgb, vec3(0.2126, 0.7152, 0.0722));
    float sat = max(center.r, max(center.g, center.b)) - min(center.r, min(center.g, center.b));
    vec3 vib = mix(vec3(luma), center.rgb, 1.0 + 0.10 * (1.0 - sat));
    vec3 outCol = vib + glow * 0.22;
    fragColor = vec4(clamp(outCol, 0.0, 1.0), center.a);
}
