shader_type spatial;

uniform vec3 duck;
uniform vec3 eye;
uniform vec3 splash;
uniform float splash_age = 10.0;

void vertex() {
	vec3 home = MODEL_MATRIX[3].xyz;
	// Part the gold along the line from camera to duck so he stays visible.
	vec3 ab = duck - eye;
	float k = clamp(dot(home - eye, ab) / max(dot(ab, ab), 0.001), 0.0, 1.0);
	vec3 away = home - (eye + ab * k);
	float d = length(away);
	vec3 off = away / max(d, 0.001) * max(mix(1.0, 1.7, k) - d, 0.0);
	// Coins under him stay put, or he leaves a dark hole.
	off *= smoothstep(duck.y - 0.45, duck.y + 0.05, home.y);
	// Ripple ring after a splash.
	float ring = length(home.xz - splash.xz) - splash_age * 14.0;
	if (home.y > -1.5) {
		off.y += sin(ring * 1.6) * exp(-splash_age * 2.0) * smoothstep(3.0, 0.0, abs(ring)) * 1.4;
	}
	VERTEX += off * mat3(MODEL_MATRIX);
}

void fragment() {
	ALBEDO = COLOR.rgb;
	METALLIC = 0.6;
	ROUGHNESS = 0.38;
	float twinkle = pow(max(sin(TIME * 2.0 + NODE_POSITION_WORLD.x + VERTEX.x * 3.0 + dot(floor(INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xz, vec2(12.9, 78.2))), 0.0), 40.0);
	EMISSION = COLOR.rgb * 0.12 + vec3(twinkle * 0.9);
}
