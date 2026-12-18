#pragma once

#import <ScreenSaver/ScreenSaver.h>

enum {
    LichenWidth = 320,
    LichenHeight = 200,
    LichenPixels = LichenWidth * LichenHeight,
    LichenFPS = 20
};

typedef struct {
    uint8_t cells[LichenPixels];
    uint32_t rng;
    uint32_t fraction;
} Lichen;

void lichen_init(Lichen *lichen);
// Advance the simulation and report whether any pixels changed.
bool lichen_advance(Lichen *lichen, uint64_t elapsed_ns);
void lichen_render(const Lichen *lichen, uint8_t pixels[LichenPixels]);

@interface LichenView : ScreenSaverView
@end
