#version 300 es
precision highp float;

in vec2 v_texcoord;
uniform sampler2D tex;
out vec4 fragColor;

void main() {
    vec4 color = texture(tex, v_texcoord);

    // Warm "night light" for reading with the lights off.
    // Reduces blue/green to cut harsh glare while keeping text readable.
    vec3 warm = vec3(color.r * 1.00, color.g * 0.78, color.b * 0.58);

    // Keep some original luminance so contrast stays comfortable for reading.
    float luma = dot(color.rgb, vec3(0.2126, 0.7152, 0.0722));
    vec3 mixed = mix(vec3(luma), warm, 0.85);

    // Slight dim for dark rooms.
    fragColor = vec4(clamp(mixed * 0.95, 0.0, 1.0), color.a);
}
