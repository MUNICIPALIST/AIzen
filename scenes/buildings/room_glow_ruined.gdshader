// То же самое, но с дырами. Дыры мешают видеокарте отсекать лишнее,
// поэтому такой шейдер надеваем только на повреждённое здание.
shader_type spatial;
render_mode cull_disabled;
#define RUINED
#include "res://scenes/buildings/room_glow_body.gdshaderinc"
