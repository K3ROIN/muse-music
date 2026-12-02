shader_type sky;

// สีท้องฟ้าพาสเทล
uniform vec3 top_color : source_color = vec3(0.45, 0.9, 0.75);
uniform vec3 bottom_color : source_color = vec3(0.75, 0.98, 0.85);
uniform float pattern_scale = 15.0;

// แสง Soft Glow นุ่มๆ ตามจังหวะเพลง
uniform vec3 glow_tint : source_color = vec3(0.88, 1.0, 0.96);
uniform float beat_pulse = 0.0;
uniform float pulse_strength = 0.14;

void sky() {
	vec3 dir = normalize(EYEDIR);
	float y = dir.y;

	// 1. ไล่เฉดสีท้องฟ้าเดิม (bottom_color -> top_color)
	float sky_t = clamp(y * 0.5 + 0.5, 0.0, 1.0);
	vec3 col = mix(bottom_color, top_color, smoothstep(0.35, 0.85, sky_t));

	// 2. ลายตารางอ่อนๆ เดิมตาม pattern_scale
	vec2 grid_uv = vec2(atan(dir.x, dir.z) / 3.14159265, y) * pattern_scale;
	vec2 grid_cell = floor(grid_uv);
	float checker = mod(grid_cell.x + grid_cell.y, 2.0);
	col = mix(col, col * 1.035, checker * smoothstep(0.0, 0.45, max(y, 0.0)));

	// 3. Soft Glow แผ่ฟุ้งละมุนจากขอบฟ้าขึ้นท้องฟ้าตามจังหวะเพลง (ไม่กระพริบแข็ง)
	float soft_band = pow(1.0 - smoothstep(-0.10, 0.85, abs(y)), 1.6);
	float soft_amount = clamp(beat_pulse * pulse_strength * (0.28 + 0.72 * soft_band), 0.0, 0.45);
	col = mix(col, col + glow_tint * 0.65, soft_amount);

	COLOR = col;
}