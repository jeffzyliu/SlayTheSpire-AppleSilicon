// Test only: loaded into a program with DYLD_INSERT_LIBRARIES, so that a test of its window needs neither the focus nor the mouse of
// the Mac. The window is real, but transparent and deaf to clicks. The focus and the pointer exist only in here; StandInDesktop.java
// moves them. The program gets the focus only if it asks for it, as with macOS. This cannot show what macOS does by itself.
// The program ends with an error if it reaches the real focus all the same.
#import <AppKit/AppKit.h>
#import <Carbon/Carbon.h>
#import <dlfcn.h>
#import <objc/runtime.h>
#pragma clang diagnostic ignored "-Wdeprecated-declarations"

#define INTERPOSE(mine, original) \
	__attribute__((used, section("__DATA,__interpose"))) static const struct { const void *a, *b; } interpose_##original = {(const void *)mine, (const void *)original}

static BOOL app_active, under_palette;
static __weak NSWindow *front;
static NSPoint mouse = {-1, -1}; // from the bottom left, as AppKit counts
static NSCursor *pointer;

static NSWindow *key_window(void) { return app_active && !under_palette && front.isVisible ? front : nil; }

static void change_focus(void (^change)(void)) {
	NSWindow *before = key_window();
	change();
	NSWindow *after = key_window();
	if (before == after) return;
	if (before) [NSNotificationCenter.defaultCenter postNotificationName:NSWindowDidResignKeyNotification object:before];
	if (after) [NSNotificationCenter.defaultCenter postNotificationName:NSWindowDidBecomeKeyNotification object:after];
}

// --- what the program asks of AppKit ---

@interface StandInFullScreenWindow : NSWindow
@end
@implementation StandInFullScreenWindow
- (BOOL)canBecomeKeyWindow { return YES; }
@end

@implementation NSApplication (StandIn)
- (BOOL)standIn_setActivationPolicy:(NSApplicationActivationPolicy)policy {
	return [self standIn_setActivationPolicy:NSApplicationActivationPolicyAccessory];
}
- (void)standIn_activateIgnoringOtherApps:(BOOL)ignore { change_focus(^{ app_active = YES; }); }
- (NSWindow *)standIn_keyWindow { return key_window(); }
@end

@implementation NSWindow (StandIn)
- (BOOL)standIn_isKeyWindow { return self == key_window(); }
- (void)standIn_makeKeyAndOrderFront:(id)sender {
	self.alphaValue = 0;
	self.ignoresMouseEvents = YES;
	change_focus(^{
		[self orderFrontRegardless];
		front = self;
	});
}
- (NSPoint)standIn_mouseLocationOutsideOfEventStream { return [self convertPointFromScreen:mouse]; }
+ (NSInteger)standIn_windowNumberAtPoint:(NSPoint)point belowWindowWithWindowNumber:(NSInteger)number {
	return front.isVisible && NSPointInRect(point, front.frame) ? front.windowNumber : 0;
}
@end

@implementation NSView (StandIn)
- (BOOL)standIn_enterFullScreenMode:(NSScreen *)screen withOptions:(NSDictionary *)options {
	NSWindow *window = [[StandInFullScreenWindow alloc] initWithContentRect:screen.frame styleMask:NSWindowStyleMaskBorderless
	                                                                backing:NSBackingStoreBuffered defer:NO];
	window.releasedWhenClosed = NO;
	window.contentView = self;
	[window makeKeyAndOrderFront:nil];
	return YES;
}
- (void)standIn_exitFullScreenModeWithOptions:(NSDictionary *)options {
	NSWindow *window = self.window;
	[self removeFromSuperview];
	[window close];
}
@end

@implementation NSEvent (StandIn)
+ (NSPoint)standIn_mouseLocation { return mouse; }
@end

@implementation NSCursor (StandIn)
- (void)standIn_set { pointer = self; }
@end

static double screen_height(void) { return NSScreen.screens[0].frame.size.height; }

static CGError warp(CGPoint point) {
	mouse = NSMakePoint(point.x, screen_height() - point.y);
	return kCGErrorSuccess;
}
static CGError move(CGDirectDisplayID display, CGPoint point) { return warp(point); }
static OSStatus transform(const ProcessSerialNumber *process, ProcessApplicationTransformState state) { return noErr; }
INTERPOSE(warp, CGWarpMouseCursorPosition);
INTERPOSE(move, CGDisplayMoveCursorToPoint);
INTERPOSE(transform, TransformProcessType);

static void exchange(Class class, SEL original, SEL mine) {
	method_exchangeImplementations(class_getInstanceMethod(class, original), class_getInstanceMethod(class, mine));
}

static void stop(const char *why) {
	fprintf(stderr, "stand-in desktop: %s\n", why);
	_exit(70);
}

__attribute__((constructor)) static void start(void) {
	// macOS removes the variable when a program of its own, such as perl, starts; then the real pointer would move
	if (dlsym(RTLD_DEFAULT, "CGWarpMouseCursorPosition") != (void *)warp) stop("not loaded at the start of the program");

	exchange(NSApplication.class, @selector(setActivationPolicy:), @selector(standIn_setActivationPolicy:));
	exchange(NSApplication.class, @selector(activateIgnoringOtherApps:), @selector(standIn_activateIgnoringOtherApps:));
	exchange(NSApplication.class, @selector(keyWindow), @selector(standIn_keyWindow));
	exchange(NSWindow.class, @selector(isKeyWindow), @selector(standIn_isKeyWindow));
	exchange(NSWindow.class, @selector(makeKeyAndOrderFront:), @selector(standIn_makeKeyAndOrderFront:));
	exchange(NSWindow.class, @selector(mouseLocationOutsideOfEventStream), @selector(standIn_mouseLocationOutsideOfEventStream));
	exchange(object_getClass(NSWindow.class), @selector(windowNumberAtPoint:belowWindowWithWindowNumber:),
	         @selector(standIn_windowNumberAtPoint:belowWindowWithWindowNumber:));
	exchange(NSView.class, @selector(enterFullScreenMode:withOptions:), @selector(standIn_enterFullScreenMode:withOptions:));
	exchange(NSView.class, @selector(exitFullScreenModeWithOptions:), @selector(standIn_exitFullScreenModeWithOptions:));
	exchange(object_getClass(NSEvent.class), @selector(mouseLocation), @selector(standIn_mouseLocation));
	exchange(NSCursor.class, @selector(set), @selector(standIn_set));

	[NSWorkspace.sharedWorkspace.notificationCenter addObserverForName:NSWorkspaceDidActivateApplicationNotification object:nil queue:nil
	                                                        usingBlock:^(NSNotification *note) {
		NSRunningApplication *app = note.userInfo[NSWorkspaceApplicationKey];
		if (app.processIdentifier == getpid()) stop("the program took the real focus");
	}];
}

// --- what StandInDesktop.java calls, on the thread of the program ---

static void on_main_thread(void (^block)(void)) { dispatch_sync(dispatch_get_main_queue(), block); }

static NSEvent *mouse_event(NSEventType type) {
	return [NSEvent mouseEventWithType:type location:[front convertPointFromScreen:mouse] modifierFlags:0
	                         timestamp:NSProcessInfo.processInfo.systemUptime windowNumber:front.windowNumber context:nil
	                       eventNumber:0 clickCount:1 pressure:1];
}

void stand_in_other_app(bool active) { on_main_thread(^{ change_focus(^{ app_active = !active; }); }); }
void stand_in_palette(bool open) { on_main_thread(^{ change_focus(^{ under_palette = open; }); }); }
void stand_in_show_arrow(void) { on_main_thread(^{ pointer = NSCursor.arrowCursor; }); }

/** x, y: points from the top left of the main display. */
void stand_in_move_mouse(double x, double y) {
	on_main_thread(^{
		warp(CGPointMake(x, y));
		[front.contentView mouseMoved:mouse_event(NSEventTypeMouseMoved)];
	});
}

/** The click that gives a window the focus does not reach its view, unless that asks for it. */
void stand_in_click(void) {
	on_main_thread(^{
		NSEvent *down = mouse_event(NSEventTypeLeftMouseDown);
		BOOL arrives = key_window() || [front.contentView acceptsFirstMouse:down];
		change_focus(^{ app_active = YES; });
		if (!arrives) return;
		[front.contentView mouseDown:down];
		[front.contentView mouseUp:mouse_event(NSEventTypeLeftMouseUp)];
	});
}

void stand_in_type(const char *text, int key_code) {
	NSString *characters = @(text);
	on_main_thread(^{
		for (NSEventType type = NSEventTypeKeyDown; type <= NSEventTypeKeyUp; type++) {
			NSEvent *event = [NSEvent keyEventWithType:type location:NSZeroPoint modifierFlags:0 timestamp:NSProcessInfo.processInfo.systemUptime
			                              windowNumber:front.windowNumber context:nil characters:characters
			               charactersIgnoringModifiers:characters isARepeat:NO keyCode:key_code];
			if (type == NSEventTypeKeyDown) [key_window().firstResponder keyDown:event];
			else [key_window().firstResponder keyUp:event];
		}
	});
}

/** The level that macOS reports for the window. */
int stand_in_window_level(void) {
	__block int level = -1;
	on_main_thread(^{
		NSArray *windows = CFBridgingRelease(CGWindowListCopyWindowInfo(kCGWindowListOptionIncludingWindow, (CGWindowID)front.windowNumber));
		if (windows.count) level = [windows[0][(id)kCGWindowLayer] intValue];
	});
	return level;
}

bool stand_in_pointer_visible(void) {
	__block bool visible = true;
	on_main_thread(^{
		if (!pointer) return;
		visible = false;
		NSBitmapImageRep *bitmap = [NSBitmapImageRep imageRepWithData:pointer.image.TIFFRepresentation];
		for (NSInteger y = 0; y < bitmap.pixelsHigh; y++)
			for (NSInteger x = 0; x < bitmap.pixelsWide; x++)
				if ([bitmap colorAtX:x y:y].alphaComponent > 0) visible = true;
	});
	return visible;
}
