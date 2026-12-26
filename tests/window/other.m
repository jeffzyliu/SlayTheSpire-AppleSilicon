// An app that takes the focus with a small window and ends after four seconds. See ../test-borderless.sh.
#import <AppKit/AppKit.h>

int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        NSApp.activationPolicy = NSApplicationActivationPolicyRegular;
        NSWindow *window = [[NSWindow alloc] initWithContentRect:NSMakeRect(100, 100, 200, 100) styleMask:NSWindowStyleMaskTitled
                                                         backing:NSBackingStoreBuffered defer:NO];
        [window makeKeyAndOrderFront:nil];
        [NSApp performSelector:@selector(terminate:) withObject:nil afterDelay:4];
        [NSApp run];
    }
    return 0;
}
