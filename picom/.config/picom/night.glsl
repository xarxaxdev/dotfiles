#version 330
in vec2 texcoord;
uniform sampler2D tex;
vec4 default_post_processing(vec4 c);
vec4 window_shader() {
    vec4 c = texelFetch(tex, ivec2(texcoord), 0);
    c.g *= 0.80; c.b *= 0.55;
    return default_post_processing(c);
}
