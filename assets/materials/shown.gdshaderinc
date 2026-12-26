// Finished colours in, what this renderer wants out: Vulkan counts light, OpenGL shows the number as it is.
vec3 shown(vec3 c) {
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	c = c * (c * (c * 0.305306 + 0.682171) + 0.012523);
#endif
	return c;
}
