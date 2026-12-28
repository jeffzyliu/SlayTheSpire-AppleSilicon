// Keep a game that is being measured behind the other windows: wait until it is the active app, then put the app that was active
// before back in front. The game window stays on screen, because macOS may slow down a hidden game.
// Usage: background PID
#import <AppKit/AppKit.h>

int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc != 2) return 2;
        pid_t pid = atoi(argv[1]);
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
            if (before.bundleURL) {
                NSWorkspaceOpenConfiguration *c = [NSWorkspaceOpenConfiguration configuration];
                c.activates = YES;
                [NSWorkspace.sharedWorkspace openApplicationAtURL:before.bundleURL configuration:c completionHandler:nil];
                [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.3]];
            }
        }
    }
    return 0;
}
