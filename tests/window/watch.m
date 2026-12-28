// Print the level of a program's window, and whether the pointer is visible, while the program has the focus and while other.m
// takes it in different ways.
// Usage: watch PID OTHER.app
//        watch PID             only what is seen after the window opened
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
        printf("%s: level %d, pointer %s\n", when, [w[(id)kCGWindowLayer] intValue],
               CGRectContainsPoint(r, mouse) ? pointer() : "elsewhere");
        return;
    }
    printf("%s: no window\n", when);
}

static BOOL is_under_pointer(pid_t pid) {
    NSInteger number = [NSWindow windowNumberAtPoint:NSEvent.mouseLocation belowWindowWithWindowNumber:0];
    NSArray *windows = CFBridgingRelease(CGWindowListCopyWindowInfo(kCGWindowListOptionIncludingWindow, (CGWindowID)number));
    return [[windows.firstObject objectForKey:(id)kCGWindowOwnerPID] intValue] == pid;
}

static BOOL open_other(NSString *app, pid_t pid) {
    NSWorkspaceOpenConfiguration *open = [NSWorkspaceOpenConfiguration configuration];
    open.activates = YES;
    open.createsNewApplicationInstance = YES; // one from the last run may be about to end
    [NSWorkspace.sharedWorkspace openApplicationAtURL:[NSURL fileURLWithPath:app] configuration:open completionHandler:nil];
    for (int i = 0; i < 50; i++) {
        if (NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier != pid) return YES;
        wait_seconds(0.1);
    }
    return NO;
}

int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc != 2 && argc != 3) return 2;
        pid_t pid = atoi(argv[1]);
        [NSApplication sharedApplication];
        if (!wait_for_front(pid)) { puts("the window never got the focus"); return 1; }
        report("with the focus", pid);
        if (argc == 2) return 0;
        NSString *other = @(argv[2]);
        if (!open_other(other, pid)) { puts("nothing took the focus"); return 1; }
        report("without it", pid);
        if (!wait_for_front(pid)) { puts("the window did not get the focus back"); return 1; }
        report("with it again", pid);

        NSTask *palette = [NSTask launchedTaskWithExecutableURL:[NSURL fileURLWithPath:[other stringByAppendingString:@"/Contents/MacOS/Other"]]
                                                      arguments:@[@"palette"] error:nil terminationHandler:nil];
        wait_seconds(0.5);
        report("under a palette", pid);
        [palette waitUntilExit];
        report("after the palette", pid);

        NSTask *thief = [NSTask launchedTaskWithExecutableURL:palette.executableURL arguments:@[@"pointer"] error:nil terminationHandler:nil];
        wait_seconds(1);
        report("after another program showed the arrow", pid);
        [thief waitUntilExit];
        if (thief.terminationStatus != 0) { puts("the other program could not show the arrow"); return 1; }

        if (!AXIsProcessTrusted()) { puts("after a click: not tested, macOS does not allow this program to click"); return 0; }
        CGPoint mouse = CGEventGetLocation((CGEventRef)CFAutorelease(CGEventCreate(NULL)));
        if (!open_other(other, pid)) { puts("nothing took the focus"); return 1; }
        wait_seconds(0.5);
        if (!is_under_pointer(pid)) { puts("after a click: the mouse is not on the window"); return 1; }
        for (CGEventType type = kCGEventLeftMouseDown; type <= kCGEventLeftMouseUp; type++) {
            CGEventPost(kCGHIDEventTap, (CGEventRef)CFAutorelease(CGEventCreateMouseEvent(NULL, type, mouse, kCGMouseButtonLeft)));
            wait_seconds(0.05);
        }
        if (!wait_for_front(pid)) { puts("the click did not give the window the focus"); return 1; }
        report("after a click", pid);
    }
    return 0;
}
