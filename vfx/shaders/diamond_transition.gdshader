shader_type canvas_item;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float diamond_pixel_size : hint_range(8.0, 160.0) = 48.0;
uniform vec4 fill_color : source_color = vec4(0.04, 0.04, 0.07, 1.0);
uniform vec2 sweep_direction = vec2(1.0, 1.0);
uniform bool is_revealing = false;
uniform float edge_feather : hint_range(0.001, 0.15) = 0.02;

void fragment() {
	vec2 frag_grid = fract(FRAGCOORD.xy / max(diamond_pixel_size, 1.0));
	float diamond_dist = abs(frag_grid.x - 0.5) + abs(frag_grid.y - 0.5); // 0.0 ~ 1.0

	// 방향 벡터 부호에 따라 UV 축을 0.0 ~ 1.0 범위로 정렬
	float axis_x = sweep_direction.x >= 0.0 ? UV.x : (1.0 - UV.x);
	float axis_y = sweep_direction.y >= 0.0 ? UV.y : (1.0 - UV.y);

	vec2 abs_dir = abs(sweep_direction);
	float dir_sum = max(abs_dir.x + abs_dir.y, 0.0001);
	float sweep_coord = (axis_x * abs_dir.x + axis_y * abs_dir.y) / dir_sum; // 0.0 ~ 1.0

	// diamond_dist(0~1) + sweep_coord * 2.0(0~2) => 총 0.0 ~ 3.0 범위
	float metric = (diamond_dist + sweep_coord * 2.0) / 3.0; // 0.0 ~ 1.0

	// progress가 0일 때 완전 투명(닫기) / 완전 불투명(열기), 1일 때 반대 보장
	float threshold = mix(-edge_feather, 1.0 + edge_feather, progress);
	float mask = 1.0 - smoothstep(threshold - edge_feather, threshold + edge_feather, metric);

	float alpha = is_revealing ? (1.0 - mask) : mask;
	COLOR = vec4(fill_color.rgb, fill_color.a * alpha);
}
