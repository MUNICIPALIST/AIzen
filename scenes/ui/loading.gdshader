shader_type canvas_item;
// Чёрная шторка экрана загрузки. Уезжает влево, край — под углом букв логотипа.

uniform float cover : hint_range(0.0, 1.0) = 1.0;
const float SLANT = 0.42;

void fragment() {
	float ratio = SCREEN_PIXEL_SIZE.x / SCREEN_PIXEL_SIZE.y;
	float lean = SLANT * ratio;
	float edge = (1.0 + lean) * cover - lean * UV.y;
	COLOR.a = 1.0 - smoothstep(edge - SCREEN_PIXEL_SIZE.x, edge + SCREEN_PIXEL_SIZE.x, UV.x);
}
