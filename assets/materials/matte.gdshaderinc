// Plain light for surfaces that do not shine.
#include "shade.gdshaderinc"

void light() {
	DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * (LIGHT_IS_DIRECTIONAL ? sun : ATTENUATION) * LIGHT_COLOR / PI;
}
