// Print the level of a program's window, and whether the pointer is visible, while that program has the focus, after
// another app took the focus, and after that app has ended.
// Usage: watch PID OTHER.app
#import <AppKit/AppKit.h>

static void wait_seconds(double seconds) {
    NSDate *end = [NSDate dateWithTimeIntervalSinceNow:seconds];
    while (end.timeIntervalSinceNow > 0) {
        NSEvent *event = [NSApp nextEventMatchingMask:NSEventMaskAny untilDate:end inMode:NSDefaultRunLoopMode dequeue:YES];
        if (event) [NSApp sendEvent:event];
    }
}

static BOOL wait_for_front(pid_t pid) {
    for (int i = 0; i < 100; i++) {
        if (NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier == pid) return YES;
        wait_seconds(0.1);
    }
    return NO;
}

static const char *pointer(void) {
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    NSImage *image = NSCursor.currentSystemCursor.image;
    if (!image) return "unknown";
    NSBitmapImageRep *bitmap = [NSBitmapImageRep imageRepWithData:image.TIFFRepresentation];
    for (NSInteger y = 0; y < bitmap.pixelsHigh; y++)
        for (NSInteger x = 0; x < bitmap.pixelsWide; x++)
            if ([bitmap colorAtX:x y:y].alphaComponent > 0) return "visible";
    return "invisible";
}

static void report(const char *when, pid_t pid) {
    pid_t front = NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier;
    wait_seconds(1);
    if (NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier != front) {
        printf("%s: something else changed the focus, try again\n", when);
        return;
    }
    NSArray *windows = CFBridgingRelease(CGWindowListCopyWindowInfo(kCGWindowListOptionOnScreenOnly, kCGNullWindowID));
    for (NSDictionary *w in windows) {
        CGRect r;
        CGRectMakeWithDictionaryRepresentation((CFDictionaryRef)w[(id)kCGWindowBounds], &r);
        if ([w[(id)kCGWindowOwnerPID] intValue] != pid || r.size.height < 100) continue;
        CGPoint mouse = CGEventGetLocation((CGEventRef)CFAutorelease(CGEventCreate(NULL)));
        if (getenv("WATCH_DEBUG")) printf("window %s, mouse %s\n", NSStringFromRect(r).UTF8String, NSStringFromPoint(mouse).UTF8String);
        printf("%s: level %d, pointer %s\n", when, [w[(id)kCGWindowLayer] intValue],
               CGRectContainsPoint(r, mouse) ? pointer() : "elsewhere");
        return;
    }
    printf("%s: no window\n", when);
}

int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc != 3) return 2;
        pid_t pid = atoi(argv[1]);
        [NSApplication sharedApplication];
        if (!wait_for_front(pid)) { puts("the window never got the focus"); return 1; }
        report("with the focus", pid);
        NSWorkspaceOpenConfiguration *open = [NSWorkspaceOpenConfiguration configuration];
        open.activates = YES;
        NSURL *other = [NSURL fileURLWithPath:@(argv[2])];
        [NSWorkspace.sharedWorkspace openApplicationAtURL:other configuration:open completionHandler:nil];
        for (int i = 0; i < 50 && NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier == pid; i++) wait_seconds(0.1);
        if (NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier == pid) { puts("nothing took the focus"); return 1; }
        report("without it", pid);
        if (!wait_for_front(pid)) { puts("the window did not get the focus back"); return 1; }
        report("with it again", pid);
    }
    return 0;
}
