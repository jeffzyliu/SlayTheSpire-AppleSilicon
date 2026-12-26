// Take the focus with a small window, and end after four seconds. See ../test-borderless.sh.
// Usage: Other           as another app
//        Other palette   as a palette like Spotlight, which takes the keyboard but leaves the other app the active one
#import <AppKit/AppKit.h>

@interface Palette : NSPanel
@end
@implementation Palette
- (BOOL)canBecomeKeyWindow { return YES; }
@end

int main(int argc, char **argv) {
    @autoreleasepool {
        BOOL palette = argc > 1 && !strcmp(argv[1], "palette");
        [NSApplication sharedApplication];
        NSApp.activationPolicy = palette ? NSApplicationActivationPolicyAccessory : NSApplicationActivationPolicyRegular;
        NSWindowStyleMask style = palette ? NSWindowStyleMaskBorderless | NSWindowStyleMaskNonactivatingPanel : NSWindowStyleMaskTitled;
        NSWindow *window = [[palette ? Palette.class : NSWindow.class alloc] initWithContentRect:NSMakeRect(100, 100, 200, 100)
                                                                                       styleMask:style backing:NSBackingStoreBuffered defer:NO];
        if (palette) {
            window.level = NSModalPanelWindowLevel;
            window.hidesOnDeactivate = NO;
        }
        [window makeKeyAndOrderFront:nil];
        [NSApp performSelector:@selector(terminate:) withObject:nil afterDelay:4];
        [NSApp run];
    }
    return 0;
}
