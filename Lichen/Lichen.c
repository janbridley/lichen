#include "Lichen.h"

enum { Bright = 30, Spread = 23, StepsPerSecond = 240000, Second = 1000000000 };

void lichen_init(Lichen *s) {
  *s = (Lichen){.rng = 0x361};
  s->cells[(LichenHeight / 2) * LichenWidth + LichenWidth / 2] = Bright;
}

static inline void seed(Lichen *s, int i) {
  if ((unsigned)i < LichenPixels && s->cells[i] == 0)
    s->cells[i] = Bright;
}

bool lichen_advance(Lichen *s, uint64_t elapsed_ns) {
  // Drop long stalls instead of replaying sleep or a suspended preview.
  if (elapsed_ns > Second / 4)
    return false;
  uint64_t work = elapsed_ns * StepsPerSecond + s->fraction;
  unsigned steps = (unsigned)(work / Second);
  s->fraction = (uint32_t)(work % Second);

  bool changed = false;
  for (unsigned step = 0; step < steps; ++step) {
    int i;
    do {
      uint32_t x = s->rng + 0x5A6A6D6Cu;
      s->rng = (x >> 1) | (x << 31);
      i = s->rng & 0xffff;
    } while (i >= LichenPixels);

    if (!s->cells[i])
      continue;
    changed = true;
    if (--s->cells[i] < Spread)
      continue;

    // Preserve the original linear addressing across row boundaries.
    seed(s, i + 1);
    seed(s, i - 1);
    seed(s, i + LichenWidth);
    seed(s, i - LichenWidth);
  }
  return changed;
}

void lichen_render(const Lichen *s, uint8_t pixels[LichenPixels]) {
  for (int i = 0; i < LichenPixels; ++i)
    pixels[i] = s->cells[i] * 255 / Bright;
}
