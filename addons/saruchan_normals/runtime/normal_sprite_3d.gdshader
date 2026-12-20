// Pixel art sprite lit with a normal map. NormalMap3D puts it on its parent Sprite3D / AnimatedSprite3D
// and feeds it the current sheet and its normal map (same size, same frames); the sprite draws the
// sheet with the UVs of the current frame.
// Normals are moved to view space by hand (sprite X right, Y up, Z to the camera) instead of using
// NORMAL_MAP, so they don't depend on the sprite's tangents and can be mirrored with flip_h / flip_v.
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_opaque, specular_disabled;

/** Colour sheet of the current frame (the whole texture or atlas it comes from). */
uniform sampler2D albedo_texture : source_color, filter_nearest;
/** Normal map of that sheet; unassigned = flat (facing the camera). */
uniform sampler2D normal_texture : hint_normal, filter_nearest;
/** Whether a normal map is assigned (false = flat normal). */
uniform bool use_normal_map = false;
/** Mirror the normals' X (the sprite is drawn with flip_h). */
uniform bool flip_h = false;
/** Mirror the normals' Y (the sprite is drawn with flip_v). */
uniform bool flip_v = false;
/** The normal map was exported with green pointing down (DirectX style). */
uniform bool green_down = false;
/** How much the normal map bends the light (0 = flat, 1 = as generated). */
uniform float relief : hint_range(0.0, 2.0) = 1.0;
/** Lit by the scene lights (false = show the texture colours as they are). */
uniform bool lit = true;
/** Lights behind the sprite plane still light it, mirrored to the front, times this
(0 = a flat card that only takes light from the front, 1 = as if they were in front). */
uniform float back_light : hint_range(0.0, 1.0) = 0.8;
/** Pixels with less alpha than this are cut (pixel art: hard edges). */
uniform float alpha_cut : hint_range(0.0, 1.0) = 0.5;
/** Billboard mode, same values as BaseMaterial3D.BillboardMode: 0 off, 1 enabled, 2 fixed Y. */
uniform int billboard = 0;

// Sprite axes (right, up, towards the camera) in view space.
varying vec3 axis_x;
varying vec3 axis_y;
varying vec3 axis_z;

void vertex() {
	if (billboard == 1) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(MAIN_CAM_INV_VIEW_MATRIX[0], MAIN_CAM_INV_VIEW_MATRIX[1],
				MAIN_CAM_INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	} else if (billboard == 2) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
				vec4(normalize(cross(vec3(0.0, 1.0, 0.0), MAIN_CAM_INV_VIEW_MATRIX[2].xyz)), 0.0),
				vec4(0.0, 1.0, 0.0, 0.0),
				vec4(normalize(cross(MAIN_CAM_INV_VIEW_MATRIX[0].xyz, vec3(0.0, 1.0, 0.0))), 0.0),
				MODEL_MATRIX[3]);
	}
	if (billboard != 0) {
		// keep the node's scale
		MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
				vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
				vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
				vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
				vec4(0.0, 0.0, 0.0, 1.0));
		MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	}
	axis_x = normalize((MODELVIEW_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz);
	axis_y = normalize((MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	axis_z = normalize((MODELVIEW_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz);
}

void fragment() {
	vec4 c = texture(albedo_texture, UV) * COLOR;
	if (c.a < alpha_cut) {
		discard;
	}
	if (lit) {
		ALBEDO = c.rgb;
	} else {
		ALBEDO = vec3(0.0);
		EMISSION = c.rgb;
	}
	ROUGHNESS = 1.0;
	vec3 n = vec3(0.0, 0.0, 1.0);
	if (use_normal_map) {
		vec2 xy = texture(normal_texture, UV).rg * 2.0 - 1.0;
		if (green_down) {
			xy.y = -xy.y;
		}
		if (flip_h) {
			xy.x = -xy.x;
		}
		if (flip_v) {
			xy.y = -xy.y;
		}
		xy *= relief;
		n = vec3(xy, sqrt(max(0.0, 1.0 - dot(xy, xy)))); // z rebuilt: works with RG-only compression too
	}
	// back face (camera behind the quad): mirror Z so it still faces the viewer
	if (!FRONT_FACING) {
		n.z = -n.z;
	}
	NORMAL = normalize(n.x * axis_x + n.y * axis_y + n.z * axis_z);
}

// Lambert diffuse, but a light behind the sprite plane is mirrored to the front: the sprite stands for
// a solid body, so a light behind and to one side should still light that side.
void light() {
	vec3 l = LIGHT;
	float k = 1.0;
	float d = dot(l, axis_z);
	if (d < 0.0) {
		l -= 2.0 * d * axis_z;
		k = back_light;
	}
	DIFFUSE_LIGHT += clamp(dot(NORMAL, l), 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI * k;
}
