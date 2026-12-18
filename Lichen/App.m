#import <AppKit/AppKit.h>

int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        [NSApp finishLaunching];
        [NSApp activate];
        NSAlert *alert = [NSAlert new];
        NSString *pane;
        alert.messageText = @"Choose Lichen in System Settings";
        if (@available(macOS 26, *)) {
            pane = @"x-apple.systempreferences:com.apple.Wallpaper-Settings.extension?ScreenSaver";
            alert.informativeText = @"Go to Wallpaper → Screen Saver → Custom and select Lichen.";
        } else {
            pane = @"x-apple.systempreferences:com.apple.ScreenSaver-Settings.extension";
            alert.informativeText = @"Go to Screen Saver and select Lichen.";
        }
        [alert addButtonWithTitle:@"Open System Settings"];
        [alert addButtonWithTitle:@"Done"];
        if ([alert runModal] == NSAlertFirstButtonReturn) {
            [NSWorkspace.sharedWorkspace openURL:[NSURL URLWithString:pane]];
        }
    }
    return 0;
}
