shader_type sky;

group_uniforms palette;
uniform vec3 day_zenith : source_color = vec3(0.35, 0.67, 0.96);
uniform vec3 day_horizon : source_color = vec3(0.76, 0.91, 1.0);
uniform vec3 dusk_zenith : source_color = vec3(0.43, 0.45, 0.74);
uniform vec3 dusk_horizon : source_color = vec3(1.0, 0.67, 0.54);
uniform vec3 night_zenith : source_color = vec3(0.08, 0.13, 0.28);
uniform vec3 night_horizon : source_color = vec3(0.27, 0.33, 0.53);
uniform vec3 cloud_day : source_color = vec3(1.0, 0.98, 0.96);
uniform vec3 cloud_day_shadow : source_color = vec3(0.72, 0.81, 0.94);
uniform vec3 cloud_dusk : source_color = vec3(1.0, 0.80, 0.73);
uniform vec3 cloud_night : source_color = vec3(0.33, 0.40, 0.64);

group_uniforms clouds;
uniform sampler2D cloud_noise : filter_linear_mipmap, repeat_enable;
uniform float cloud_coverage : hint_range(0.0, 1.0) = 0.49;
uniform float cloud_softness : hint_range(0.015, 0.13) = 0.045;
uniform float cloud_scale : hint_range(0.1, 0.85) = 0.32;
uniform float cloud_wind : hint_range(0.0, 0.03) = 0.006;

group_uniforms celestial;
uniform float sun_radius_degrees : hint_range(1.0, 7.0, 0.1) = 3.4;
uniform float sun_glow_strength : hint_range(0.0, 1.5, 0.05) = 0.75;
uniform float moon_radius_degrees : hint_range(1.0, 7.0, 0.1) = 2.8;

group_uniforms;
uniform vec3 sun_direction = vec3(0.57, 0.71, -0.41);
uniform float cloud_clock = 0.0;

float cloud_shape(vec2 uv) {
	float broad = texture(cloud_noise, uv).r;
	float detail = texture(cloud_noise, uv * 2.4 + vec2(0.31, 0.52)).r;
	return mix(broad, detail, 0.23);
}

float stars(vec3 direction) {
	vec2 grid = direction.xz / (max(direction.y, 0.0) + 0.52) * 112.0;
	vec2 cell = floor(grid);
	vec2 hash = fract(sin(vec2(dot(cell, vec2(127.1, 311.7)),
		dot(cell, vec2(269.5, 183.3)))) * 43758.5453);
	vec2 offset = (hash - 0.5) * 0.52;
	float radius = length(fract(grid) - 0.5 - offset);
	return step(0.974, hash.x) * (1.0 - smoothstep(0.035, 0.16, radius))
		* smoothstep(0.10, 0.32, direction.y);
}

void sky() {
	vec3 direction = EYEDIR;
	float elevation = sun_direction.y;
	float daylight = smoothstep(-0.15, 0.24, elevation);
	float twilight = smoothstep(-0.30, -0.03, elevation)
		* (1.0 - smoothstep(0.04, 0.43, elevation));
	float height = pow(clamp(direction.y, 0.0, 1.0), 0.60);

	vec3 horizon = mix(mix(night_horizon, day_horizon, daylight), dusk_horizon, twilight * 0.88);
	vec3 zenith = mix(mix(night_zenith, day_zenith, daylight), dusk_zenith, twilight * 0.54);
	vec3 color = mix(horizon, zenith, height);

	if (!AT_CUBEMAP_PASS && direction.y > -0.025) {
		float horizon_fade = smoothstep(-0.025, 0.09, direction.y);
		float facing_sun = dot(direction, sun_direction);
		float sun_halo = smoothstep(0.78, 0.999, facing_sun);
		color += vec3(0.21, 0.12, 0.055) * sun_halo * twilight * horizon_fade;

		float nighttime = (1.0 - smoothstep(-0.24, -0.03, elevation));
		if (nighttime > 0.0) {
			color += vec3(0.69, 0.80, 1.0) * stars(direction) * nighttime * 0.65;
		}

		vec2 wind = vec2(1.0, 0.36) * cloud_clock * cloud_wind;
		vec2 uv = direction.xz / (max(direction.y, 0.04) + 0.25) * cloud_scale + wind;
		float shape = cloud_shape(uv);
		float cutoff = mix(0.73, 0.33, cloud_coverage);
		float cloud_mask = smoothstep(cutoff - cloud_softness, cutoff + cloud_softness, shape);
		cloud_mask *= smoothstep(0.025, 0.29, direction.y);

		float top_light = smoothstep(-0.10, 0.07, shape - cloud_shape(uv + vec2(0.019, 0.031)));
		vec3 lit_cloud = mix(cloud_day_shadow, cloud_day, mix(0.38, 0.95, top_light));
		lit_cloud = mix(lit_cloud, cloud_dusk, twilight * 0.63);
		vec3 cloud_color = mix(cloud_night * mix(0.77, 1.0, top_light), lit_cloud, max(daylight, twilight * 0.75));
		color = mix(color, cloud_color, cloud_mask * 0.94);

		// Clip the discs at the horizon, not by the height of their centers.
		float horizon_cut = smoothstep(-0.002, 0.002, direction.y);
		float sun_radius = radians(sun_radius_degrees);
		float moon_radius = radians(moon_radius_degrees);
		float sun_disc = smoothstep(cos(sun_radius + 0.002), cos(sun_radius - 0.002), facing_sun);
		float moon_disc = smoothstep(cos(moon_radius + 0.002), cos(moon_radius - 0.002), -facing_sun);
		float sun_core = smoothstep(cos(sun_radius), 1.0, facing_sun);
		float moon_core = smoothstep(cos(moon_radius), 1.0, -facing_sun);
		float disc_visibility = horizon_cut * (1.0 - cloud_mask * 0.52);
		vec3 sun_color = mix(vec3(1.0, 0.54, 0.24), vec3(1.0, 0.99, 0.92), sun_core);
		vec3 moon_color = mix(vec3(0.48, 0.66, 0.93), vec3(0.86, 0.94, 1.0), moon_core);
		float sun_visibility = horizon_cut * (1.0 - smoothstep(0.0, 0.12, cloud_mask));
		float wide_glow = smoothstep(cos(sun_radius * 4.1), 1.0, facing_sun);
		float tight_glow = smoothstep(cos(sun_radius * 1.7), 1.0, facing_sun);
		vec3 glow_color = vec3(1.0, 0.61, 0.24);
		color += glow_color * (wide_glow * 0.4 + tight_glow * 0.6)
			* sun_glow_strength * sun_visibility;
		color = mix(color, sun_color, sun_disc * sun_visibility);
		color = mix(color, moon_color, moon_disc * disc_visibility);
	}

	COLOR = color;
}
