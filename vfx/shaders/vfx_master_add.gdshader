shader_type canvas_item;
render_mode blend_add;

// 공용 2D VFX 마스터 셰이더 (Additive 블렌드 변형)
// vfx_master.gdshader와 uniform 완전 동일

uniform bool remove_black_bg = false;
uniform float black_cutoff : hint_range(0.0, 0.5) = 0.05;
uniform float hdr_boost : hint_range(0.5, 5.0) = 1.8;
uniform float glow_threshold : hint_range(0.0, 1.0) = 0.5;
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float luma = dot(tex.rgb, vec3(0.299, 0.587, 0.114));

	if (remove_black_bg) {
		float bg_alpha = smoothstep(black_cutoff, black_cutoff + 0.15, luma);
		tex.a *= bg_alpha;
	}

	float safe_threshold = min(glow_threshold, 0.999);
	float core_mask = smoothstep(safe_threshold, 1.0, luma);
	float boost = mix(1.0, hdr_boost, core_mask);
	vec3 rgb = tex.rgb * tint_color.rgb * boost;
	COLOR = vec4(rgb, tex.a * tint_color.a);
}
