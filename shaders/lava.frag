#version 460 core
#include <flutter/runtime_effect.glsl>

// Port of the Godot shader scripts/lava.gdshader, extended into a full-screen
// background shader: every pixel casts a ray, intersects the lava/water plane
// (y = uLavaY) and evaluates the original cellular "lava cracks" pattern there.
// 0 = molten lava (hell), 1 = calm heavenly water (Jannah ending).

uniform vec2 uSize;
uniform float uTime;
uniform float uHeaven;
uniform vec3 uCamPos;
uniform vec3 uCamRight;
uniform vec3 uCamUp;
uniform vec3 uCamFwd;
uniform float uFocal;
uniform vec3 uBg;
uniform vec3 uFog;
uniform float uFogDensity;
uniform float uLavaY;

out vec4 fragColor;

vec2 hash2(vec2 p) {
  p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
  return fract(sin(p) * 43758.5453);
}

void main() {
  vec2 fc = FlutterFragCoord().xy;
  vec2 ndc = (fc - 0.5 * uSize) / uFocal;
  vec3 dir = normalize(uCamFwd + uCamRight * ndc.x - uCamUp * ndc.y);
  vec3 col = uBg;

  if (dir.y < -0.0005) {
    float t = (uLavaY - uCamPos.y) / dir.y;
    if (t > 0.0) {
      vec3 wpos = uCamPos + dir * t;

      // ---- original lava.gdshader pattern, in world space ----
      vec2 uv = wpos.xz * 0.28 + vec2(uTime * 0.02, uTime * 0.035);
      vec2 n = floor(uv);
      vec2 f = fract(uv);
      float d1 = 8.0;
      float d2 = 8.0;
      for (int j = -1; j <= 1; j++) {
        for (int i = -1; i <= 1; i++) {
          vec2 g = vec2(float(i), float(j));
          vec2 o = hash2(n + g);
          o = 0.5 + 0.5 * sin(uTime * 0.35 + 6.2831 * o);
          vec2 r = g + o - f;
          float d = dot(r, r);
          if (d < d1) {
            d2 = d1;
            d1 = d;
          } else if (d < d2) {
            d2 = d;
          }
        }
      }
      float edge = sqrt(d2) - sqrt(d1);
      float crack = 1.0 - smoothstep(0.0, 0.14, edge);
      float pulse = 0.85 + 0.15 * sin(uTime * 1.3 + wpos.z * 0.2);
      vec3 crust = mix(vec3(0.10, 0.015, 0.01), vec3(0.32, 0.05, 0.02), sqrt(d1));
      vec3 lavaCol = crust + crack * vec3(1.7, 0.6, 0.1) * pulse;
      vec3 waterCol = mix(vec3(0.05, 0.32, 0.42), vec3(0.55, 0.95, 0.95),
                          crack * 0.45 + 0.1 * (1.0 - sqrt(d1)));
      col = mix(lavaCol, waterCol, uHeaven);

      // exponential depth fog, like Godot's Environment fog
      float dist = t * dot(dir, uCamFwd);
      float fog = 1.0 - exp(-uFogDensity * dist);
      col = mix(col, uFog, clamp(fog, 0.0, 1.0));
    }
  } else {
    // sky: flat background with a soft haze band near the horizon
    float haze = exp(-dir.y * 9.0);
    col = mix(uBg, uFog, 0.55 * haze);
  }

  // thin glowing line where lava meets the horizon
  col += uFog * 0.22 * exp(-abs(dir.y) * 26.0);
  fragColor = vec4(clamp(col, 0.0, 1.0), 1.0);
}
