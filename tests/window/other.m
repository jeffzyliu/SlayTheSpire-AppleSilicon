// Take the focus with a small window, and end after four seconds. See ../test-borderless.sh.
// Usage: Other           as another app
//        Other palette   as a palette like Spotlight, which takes the keyboard but leaves the other app the active one
//        Other pointer   without a window: show the arrow from the background, as the crosshair of a screenshot leaves it
#import <AppKit/AppKit.h>

// not in a header of macOS: which program may change the pointer while another one is active
extern int CGSMainConnectionID(void);
extern int CGSSetConnectionProperty(int connection, int target, CFStringRef key, CFTypeRef value);

@interface Palette : NSPanel
@end
@implementation Palette
- (BOOL)canBecomeKeyWindow { return YES; }
@end

static BOOL show_arrow(void) {
    CGSSetConnectionProperty(CGSMainConnectionID(), CGSMainConnectionID(), CFSTR("SetsCursorInBackground"), kCFBooleanTrue);
    NSData *arrow = NSCursor.arrowCursor.image.TIFFRepresentation;
    // more than once: the other program may hide it again before it is seen here
    for (int i = 0; i < 20; i++) {
        [NSCursor.IBeamCursor set]; // AppKit may skip a pointer that it set before
        [NSCursor.arrowCursor set];
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
        if ([NSCursor.currentSystemCursor.image.TIFFRepresentation isEqual:arrow]) return YES;
        usleep(20000);
    }
    return NO;
}

int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc > 1 && !strcmp(argv[1], "pointer")) {
            [NSApplication sharedApplication];
            NSApp.activationPolicy = NSApplicationActivationPolicyAccessory;
            if (!show_arrow()) return 1;
            sleep(3);
            return 0;
        }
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
