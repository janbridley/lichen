#import "Lichen.h"
#import <QuartzCore/QuartzCore.h>
#include <time.h>

// The simulation runs independently of the display refresh rate.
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

@implementation LichenView {
  Lichen _lichen;
  CGColorSpaceRef _gray;
  uint64_t _lastTick;
  BOOL _requested, _sleeping, _running;
}

- (instancetype)initWithFrame:(NSRect)frame isPreview:(BOOL)preview {
  if ((self = [super initWithFrame:frame isPreview:preview])) {
    lichen_init(&_lichen);
    _gray = CGColorSpaceCreateDeviceGray();
    self.animationTimeInterval = 1.0 / LichenFPS;
    self.wantsLayer = YES;
    self.layerContentsRedrawPolicy = NSViewLayerContentsRedrawOnSetNeedsDisplay;
    self.needsDisplay = YES;

    NSNotificationCenter *workspace = NSWorkspace.sharedWorkspace.notificationCenter;
    [workspace addObserver:self selector:@selector(displayChanged:)
                      name:NSWorkspaceScreensDidSleepNotification object:nil];
    [workspace addObserver:self selector:@selector(displayChanged:)
                      name:NSWorkspaceScreensDidWakeNotification object:nil];
    // Some hosts keep a view alive without sending stopAnimation.
    [NSDistributedNotificationCenter.defaultCenter addObserver:self
      selector:@selector(saverWillStop:) name:@"com.apple.screensaver.willstop" object:nil];
  }
  return self;
}

- (void)dealloc {
  [NSDistributedNotificationCenter.defaultCenter removeObserver:self];
  [NSWorkspace.sharedWorkspace.notificationCenter removeObserver:self];
  CGColorSpaceRelease(_gray);
}

// ScreenSaverView holds the only timer for the screensaver.
//
// A wake can resume a paused session but must never restart a dismissed one.
- (void)syncAnimation {
  BOOL run = _requested && !_sleeping && self.window && !NSIsEmptyRect(self.bounds);
  if (_running == run) return;
  _running = run;
  if (run) {
    _lastTick = clock_gettime_nsec_np(CLOCK_UPTIME_RAW);
    [super startAnimation];
  } else {
    [super stopAnimation];
  }
}

- (void)startAnimation {
  _requested = YES;
  [self syncAnimation];
}

- (void)stopAnimation {
  _requested = NO;
  [self syncAnimation];
}

- (void)displayChanged:(NSNotification *)note {
  _sleeping = [note.name isEqual:NSWorkspaceScreensDidSleepNotification];
  [self syncAnimation];
}

- (void)saverWillStop:(NSNotification *)note {
  [self stopAnimation];
}

- (void)viewDidMoveToWindow {
  [super viewDidMoveToWindow];
  // Older hosts can attach the view without calling startAnimation.
  _requested = self.window != nil;
  [self syncAnimation];
}

- (void)setFrameSize:(NSSize)size {
  [super setFrameSize:size];
  [self syncAnimation];
}

- (void)animateOneFrame {
  if (!_running) return;
  uint64_t now = clock_gettime_nsec_np(CLOCK_UPTIME_RAW);
  uint64_t elapsed = now - _lastTick;
  _lastTick = now;
  if (lichen_advance(&_lichen, elapsed)) self.needsDisplay = YES;
}

- (BOOL)isOpaque { return YES; }
- (BOOL)wantsUpdateLayer { return YES; }

- (void)updateLayer {
  // Core Animation can keep a frame after the simulation has advanced.
  NSMutableData *pixels = [NSMutableData dataWithLength:LichenPixels];
  if (!pixels) return;
  lichen_render(&_lichen, pixels.mutableBytes);
  CGDataProviderRef provider = CGDataProviderCreateWithCFData((__bridge CFDataRef)pixels);
  if (!provider) return;
  CGImageRef image = CGImageCreate(LichenWidth, LichenHeight, 8, 8, LichenWidth,
                                   _gray, (CGBitmapInfo)kCGImageAlphaNone, provider,
                                   NULL, false, kCGRenderingIntentDefault);
  CGDataProviderRelease(provider);
  if (!image) return;
  [CATransaction begin];
  [CATransaction setDisableActions:YES];
  self.layer.opaque = YES;
  self.layer.contentsGravity = kCAGravityResize;
  self.layer.magnificationFilter = kCAFilterNearest;
  self.layer.contents = (__bridge id)image;
  [CATransaction commit];
  CGImageRelease(image);
}

@end

// ScreenSaver.framework exports these classes without public headers.
@interface ScreenSaverExtension : NSObject
@end
@interface ScreenSaverViewController : NSViewController
@end

@interface LichenExtension : ScreenSaverExtension
@end
@implementation LichenExtension
@end

@interface LichenViewController : ScreenSaverViewController
@end
@implementation LichenViewController
- (void)loadView {
  // The host supplies the actual size after attaching the remote view.
  LichenView *view = [[LichenView alloc] initWithFrame:NSZeroRect isPreview:NO];
  view.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
  self.view = view;
}
@end
