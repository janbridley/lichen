#import "Lichen.h"
#import <QuartzCore/QuartzCore.h>
#include <assert.h>

// macOS only creates the controller inside a view service. Check the bundle's
// class names against the linked adapter and exercise its view independently.
static void testManifest(void) {
    NSString *dir = NSFileManager.defaultManager.currentDirectoryPath;
    NSBundle *app = [NSBundle bundleWithPath:[dir stringByAppendingPathComponent:@"Lichen/Build/Lichen.app"]];
    NSBundle *ext = [NSBundle bundleWithPath:[app.builtInPlugInsPath stringByAppendingPathComponent:@"LichenExtension.appex"]];
    NSDictionary *info = ext.infoDictionary;
    NSDictionary *point = info[@"NSExtension"];
    assert([app.bundleIdentifier isEqual:@"com.janbridley.lichen"]);
    assert([app.executablePath.lastPathComponent isEqual:@"Lichen"]);
    assert([ext.executablePath.lastPathComponent isEqual:@"LichenExtension"]);
    assert([ext.bundleIdentifier isEqual:@"com.janbridley.lichen.Extension"]);
    assert([info[@"CFBundleVersion"] isEqual:app.infoDictionary[@"CFBundleVersion"]]);
    assert([point[@"NSExtensionPointIdentifier"] isEqual:@"com.apple.screensaver"]);
    assert([info[@"SSENeedsAnimationTimer"] boolValue]);
    assert(NSClassFromString(info[@"NSExtensionContextClass"]));
    Class principal = NSClassFromString(point[@"NSExtensionPrincipalClass"]);
    Class controller = NSClassFromString(info[@"ScreenSaverViewControllerClass"]);
    assert([principal isSubclassOfClass:NSClassFromString(@"ScreenSaverExtension")]);
    assert([controller isSubclassOfClass:NSClassFromString(@"ScreenSaverViewController")]);
    NSImage *thumbnail = [ext imageForResource:info[@"CFBundleIconFile"]];
    assert(NSEqualSizes(thumbnail.size, NSMakeSize(107, 65)));
}

static void testView(void) {
    LichenView *view = [[LichenView alloc] initWithFrame:NSMakeRect(0, 0, 640, 400) isPreview:NO];
    assert(view.wantsUpdateLayer && view.animationTimeInterval == 1.0 / LichenFPS);
    [view updateLayer];
    CGImageRef image = (__bridge CGImageRef)view.layer.contents;
    assert(image && CGImageGetWidth(image) == LichenWidth && CGImageGetHeight(image) == LichenHeight);
    assert(CGImageGetBitsPerPixel(image) == 8 && [view.layer.magnificationFilter isEqual:kCAFilterNearest]);
    CFDataRef data = CGDataProviderCopyData(CGImageGetDataProvider(image));
    assert(CFDataGetLength(data) == LichenPixels);
    assert(CFDataGetBytePtr(data)[LichenPixels / 2 + LichenWidth / 2] == 255);
    CFRelease(data);
    [view startAnimation];
    assert(!view.isAnimating); // detached
    [view stopAnimation];
    [view animateOneFrame];   // late callback
    assert(!view.isAnimating);
}

@interface MeasuredView : LichenView
@property int ticks;
@end
@implementation MeasuredView
- (void)animateOneFrame {
    self.ticks++;
    [super animateOneFrame];
}
@end

static void waitForTicks(void) {
    [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.25]];
}

static void testWindow(void) {
    [NSApplication sharedApplication];
    [NSApp setActivationPolicy:NSApplicationActivationPolicyProhibited];
    NSWindow *window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 640, 400)
        styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO];
    MeasuredView *view = [[MeasuredView alloc] initWithFrame:NSZeroRect isPreview:NO];
    [window.contentView addSubview:view];
    assert(!view.isAnimating);
    [view setFrameSize:window.contentView.bounds.size];
    assert(view.isAnimating); // no explicit start from the host
    waitForTicks();
    assert(view.ticks > 0);
    NSNotificationCenter *center = NSWorkspace.sharedWorkspace.notificationCenter;
    [center postNotificationName:NSWorkspaceScreensDidSleepNotification object:nil];
    int paused = view.ticks;
    waitForTicks();
    assert(!view.isAnimating && view.ticks == paused);
    [center postNotificationName:NSWorkspaceScreensDidWakeNotification object:nil];
    waitForTicks();
    assert(view.isAnimating && view.ticks > paused);
    for (int i = 0; i < 10; i++) {
        [view startAnimation];
        [view startAnimation];
        assert(view.isAnimating);
        [view stopAnimation];
        [view stopAnimation];
        assert(!view.isAnimating);
    }
    [center postNotificationName:NSWorkspaceScreensDidWakeNotification object:nil];
    paused = view.ticks;
    waitForTicks();
    assert(!view.isAnimating && view.ticks == paused);
    [view startAnimation];
    [view removeFromSuperview];
    assert(!view.isAnimating);
}

void testExtension(BOOL useWindow) {
    testManifest();
    testView();
    puts("Passed extension metadata, classes, thumbnail and rendered image.");
    if (useWindow) {
        testWindow();
        puts("Passed attachment, simulated sleep/wake, repeated start/stop and detachment.");
    }
}
