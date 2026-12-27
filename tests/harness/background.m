// Keep a game that is being started from taking the focus: wait until it is the active app, then either hide it
// ("hide") or put the app that was active before back in front ("behind"), with the game window still on screen.
// Usage: background hide|behind PID
#import <AppKit/AppKit.h>

int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc != 3) return 2;
        BOOL hide = !strcmp(argv[1], "hide");
        pid_t pid = atoi(argv[2]);
        NSRunningApplication *before = NSWorkspace.sharedWorkspace.frontmostApplication;
        // the game activates itself more than once while it starts, so keep watching for a while
        NSDate *end = [NSDate dateWithTimeIntervalSinceNow:15];
        while (end.timeIntervalSinceNow > 0 && !kill(pid, 0)) {
            [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.02]];
            NSRunningApplication *front = NSWorkspace.sharedWorkspace.frontmostApplication;
            if (front.processIdentifier != pid) {
                before = front;
                continue;
            }
            if (hide) {
                [front hide];
            } else if (before.bundleURL) {
                NSWorkspaceOpenConfiguration *c = [NSWorkspaceOpenConfiguration configuration];
                c.activates = YES;
                [NSWorkspace.sharedWorkspace openApplicationAtURL:before.bundleURL configuration:c completionHandler:nil];
                [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.3]];
            }
        }
    }
    return 0;
}
