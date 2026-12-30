// Test only: loaded into a program with DYLD_INSERT_LIBRARIES, so that a test of its window needs neither the focus nor the mouse of
// the Mac. The window is real, but transparent and deaf to clicks. The focus and the pointer exist only in here; StandInDesktop.java
// moves them. The program gets the focus only if it asks for it, as with macOS, or from the start with $STAND_IN_FOCUS. This cannot show
// what macOS does by itself.
// The program ends with an error if it reaches the real focus all the same.
#import <AppKit/AppKit.h>
#import <Carbon/Carbon.h>
#import <IOKit/hidsystem/IOLLEvent.h>
#import <dlfcn.h>
#import <objc/runtime.h>
#import "../harness/old_library.h"
#pragma clang diagnostic ignored "-Wdeprecated-declarations"

#define INTERPOSE(mine, original) \
	__attribute__((used, section("__DATA,__interpose"))) static const struct { const void *a, *b; } interpose_##original = {(const void *)mine, (const void *)original}

static BOOL app_active, under_palette;
static NSPointerArray *windows; // weak, those that asked for the keyboard; the last visible one has it, so a window that closes gives it back
static __weak NSWindow *notified;
static NSPoint mouse = {-1, -1}; // from the bottom left, as AppKit counts
static NSCursor *pointer;
static int hides; // macOS counts them too
static BOOL covered; // by a window of another program, where the mouse is

static void hide_pointer(void) { hides++; }
static void unhide_pointer(void) { if (hides > 0) hides--; }

static NSWindow *front(void) {
	for (NSUInteger i = windows.count; i > 0; i--) {
		NSWindow *window = [windows pointerAtIndex:i - 1];
		if (window.isVisible) return window;
	}
	return nil;
}

static NSWindow *key_window(void) { return app_active && !under_palette ? front() : nil; }

static void focus_changed(void) {
	NSWindow *before = notified, *after = key_window();
	if (before == after) return;
	notified = after;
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
- (void)standIn_activateIgnoringOtherApps:(BOOL)ignore {
	app_active = YES;
	focus_changed();
}
- (NSWindow *)standIn_keyWindow { return key_window(); }
@end

@implementation NSWindow (StandIn)
- (BOOL)standIn_isKeyWindow { return self == key_window(); }
- (instancetype)standIn_initWithContentRect:(NSRect)rect styleMask:(NSWindowStyleMask)style backing:(NSBackingStoreType)backing defer:(BOOL)defer {
	NSWindow *window = [self standIn_initWithContentRect:rect styleMask:style backing:backing defer:defer];
	window.alphaValue = 0;
	window.ignoresMouseEvents = YES;
	return window;
}
- (void)standIn_setAlphaValue:(CGFloat)alpha { [self standIn_setAlphaValue:0]; }
- (void)standIn_setIgnoresMouseEvents:(BOOL)ignores { [self standIn_setIgnoresMouseEvents:YES]; }
- (void)standIn_makeKeyWindow {
	if (!self.canBecomeKeyWindow) return; // macOS gives such a window no keyboard
	[windows addPointer:(__bridge void *)self];
	focus_changed();
}
- (void)standIn_makeKeyAndOrderFront:(id)sender {
	[self orderFrontRegardless];
	[self makeKeyWindow];
}
- (void)standIn_orderFront:(id)sender {
	[self standIn_orderFront:sender];
	focus_changed();
}
- (void)standIn_orderOut:(id)sender {
	[self standIn_orderOut:sender];
	focus_changed();
}
- (void)standIn_close {
	[self standIn_close];
	focus_changed();
}
- (NSPoint)standIn_mouseLocationOutsideOfEventStream { return [self convertPointFromScreen:mouse]; }
+ (NSInteger)standIn_windowNumberAtPoint:(NSPoint)point belowWindowWithWindowNumber:(NSInteger)number {
	return !covered && NSPointInRect(point, front().frame) ? front().windowNumber : 0;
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
+ (void)standIn_hide { hide_pointer(); }
+ (void)standIn_unhide { unhide_pointer(); }
@end

static double screen_height(void) { return NSScreen.screens[0].frame.size.height; }

static CGError warp(CGPoint point) {
	mouse = NSMakePoint(point.x, screen_height() - point.y);
	return kCGErrorSuccess;
}
static CGError move(CGDirectDisplayID display, CGPoint point) { return warp(point); }
static CGError hide(CGDirectDisplayID display) { hide_pointer(); return kCGErrorSuccess; }
static CGError show(CGDirectDisplayID display) { unhide_pointer(); return kCGErrorSuccess; }
static CGError associate(boolean_t connected) { return kCGErrorSuccess; }
static OSStatus transform(const ProcessSerialNumber *process, ProcessApplicationTransformState state) { return noErr; }

static CGSize other_size; // of the main display, in points; nothing: the real one
static CGRect display_bounds(CGDirectDisplayID display) {
	CGRect bounds = CGDisplayBounds(display);
	if (display == CGMainDisplayID() && other_size.width > 0) bounds.size = other_size;
	return bounds;
}
INTERPOSE(display_bounds, CGDisplayBounds);
INTERPOSE(warp, CGWarpMouseCursorPosition);
INTERPOSE(move, CGDisplayMoveCursorToPoint);
INTERPOSE(hide, CGDisplayHideCursor);
INTERPOSE(show, CGDisplayShowCursor);
INTERPOSE(associate, CGAssociateMouseAndMouseCursorPosition);
INTERPOSE(transform, TransformProcessType);

#ifdef __x86_64__
static void redirect(const struct mach_header *header, intptr_t slide) {
	const struct replacement functions[] = {
		{"_CGWarpMouseCursorPosition", warp}, {"_CGDisplayMoveCursorToPoint", move}, {"_CGDisplayHideCursor", hide},
		{"_CGDisplayShowCursor", show}, {"_CGAssociateMouseAndMouseCursorPosition", associate},
	};
	replace_imports(header, slide, "liblwjgl", functions, sizeof functions / sizeof *functions);
}
#endif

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

	windows = [NSPointerArray weakObjectsPointerArray];
	app_active = getenv("STAND_IN_FOCUS") != NULL;
	exchange(NSApplication.class, @selector(setActivationPolicy:), @selector(standIn_setActivationPolicy:));
	exchange(NSApplication.class, @selector(activateIgnoringOtherApps:), @selector(standIn_activateIgnoringOtherApps:));
	exchange(NSApplication.class, @selector(keyWindow), @selector(standIn_keyWindow));
	exchange(NSWindow.class, @selector(isKeyWindow), @selector(standIn_isKeyWindow));
	exchange(NSWindow.class, @selector(initWithContentRect:styleMask:backing:defer:), @selector(standIn_initWithContentRect:styleMask:backing:defer:));
	exchange(NSWindow.class, @selector(setAlphaValue:), @selector(standIn_setAlphaValue:));
	exchange(NSWindow.class, @selector(setIgnoresMouseEvents:), @selector(standIn_setIgnoresMouseEvents:));
	exchange(NSWindow.class, @selector(makeKeyWindow), @selector(standIn_makeKeyWindow));
	exchange(NSWindow.class, @selector(orderFront:), @selector(standIn_orderFront:));
	exchange(NSWindow.class, @selector(makeKeyAndOrderFront:), @selector(standIn_makeKeyAndOrderFront:));
	exchange(NSWindow.class, @selector(orderOut:), @selector(standIn_orderOut:));
	exchange(NSWindow.class, @selector(close), @selector(standIn_close));
	exchange(NSWindow.class, @selector(mouseLocationOutsideOfEventStream), @selector(standIn_mouseLocationOutsideOfEventStream));
	exchange(object_getClass(NSWindow.class), @selector(windowNumberAtPoint:belowWindowWithWindowNumber:),
	         @selector(standIn_windowNumberAtPoint:belowWindowWithWindowNumber:));
	exchange(NSView.class, @selector(enterFullScreenMode:withOptions:), @selector(standIn_enterFullScreenMode:withOptions:));
	exchange(NSView.class, @selector(exitFullScreenModeWithOptions:), @selector(standIn_exitFullScreenModeWithOptions:));
	exchange(object_getClass(NSEvent.class), @selector(mouseLocation), @selector(standIn_mouseLocation));
	exchange(NSCursor.class, @selector(set), @selector(standIn_set));
	exchange(object_getClass(NSCursor.class), @selector(hide), @selector(standIn_hide));
	exchange(object_getClass(NSCursor.class), @selector(unhide), @selector(standIn_unhide));
#ifdef __x86_64__
	_dyld_register_func_for_add_image(redirect);
#endif

	for (NSString *name in @[NSWindowDidMiniaturizeNotification, NSWindowDidDeminiaturizeNotification]) {
		[NSNotificationCenter.defaultCenter addObserverForName:name object:nil queue:nil usingBlock:^(NSNotification *note) { focus_changed(); }];
	}
	[NSWorkspace.sharedWorkspace.notificationCenter addObserverForName:NSWorkspaceDidActivateApplicationNotification object:nil queue:nil
	                                                        usingBlock:^(NSNotification *note) {
		NSRunningApplication *app = note.userInfo[NSWorkspaceApplicationKey];
		if (app.processIdentifier == getpid()) stop("the program took the real focus");
	}];
}

// --- what StandInDesktop.java calls, on the thread of the program ---

static void on_main_thread(void (^block)(void)) { dispatch_sync(dispatch_get_main_queue(), block); }

static NSEvent *wheel_event(int lines) {
	CGEventRef event = CGEventCreateScrollWheelEvent(NULL, kCGScrollEventUnitLine, 1, lines);
	NSEvent *result = [NSEvent eventWithCGEvent:event];
	CFRelease(event);
	return result;
}

static NSEvent *mouse_event(NSEventType type) {
	return [NSEvent mouseEventWithType:type location:[front() convertPointFromScreen:mouse] modifierFlags:0
	                         timestamp:NSProcessInfo.processInfo.systemUptime windowNumber:front().windowNumber context:nil
	                       eventNumber:0 clickCount:1 pressure:1];
}

void stand_in_show_arrow(void) { on_main_thread(^{ pointer = NSCursor.arrowCursor; }); }

// what takes the focus also shows its own pointer
void stand_in_other_app(bool active) {
	on_main_thread(^{
		app_active = !active;
		focus_changed();
	});
	if (active) stand_in_show_arrow();
}
void stand_in_palette(bool open) {
	on_main_thread(^{
		under_palette = open;
		focus_changed();
	});
	if (open) stand_in_show_arrow();
}

void stand_in_cover(bool cover) { on_main_thread(^{ covered = cover; }); }

/** As a tool that arranges windows does it: 0 fill the screen, 1 move aside, 2 a small window. */
void stand_in_arrange(int how) {
	on_main_thread(^{
		NSRect screen = NSScreen.screens[0].frame;
		if (how == 0) [front() setFrame:screen display:YES];
		if (how == 1) [front() setFrameOrigin:NSMakePoint(front().frame.origin.x + 100, front().frame.origin.y)];
		if (how == 2) [front() setFrame:NSMakeRect(100, 100, 600, 400) display:YES];
	});
}

bool stand_in_in_mission_control(void) {
	__block bool in;
	on_main_thread(^{
		NSWindowCollectionBehavior wanted = NSWindowCollectionBehaviorManaged | NSWindowCollectionBehaviorParticipatesInCycle
			| NSWindowCollectionBehaviorFullScreenAuxiliary;
		in = (front().collectionBehavior & wanted) == wanted;
	});
	return in;
}

/** How many of the views are still there that a window had at one of these calls. */
int stand_in_views_alive(void) {
	static NSHashTable *views;
	__block int alive;
	on_main_thread(^{
		if (!views) views = [NSHashTable weakObjectsHashTable];
		@autoreleasepool {
			if (front()) [views addObject:front().contentView];
			alive = (int)views.allObjects.count;
		}
	});
	return alive;
}

/** x, y: points from the top left of the main display. */
void stand_in_move_mouse(double x, double y) {
	on_main_thread(^{
		warp(CGPointMake(x, y));
		[front().contentView mouseMoved:mouse_event(NSEventTypeMouseMoved)];
	});
}

/** The click that gives a window the focus does not reach its view, unless that asks for it. */
void stand_in_click(void) {
	on_main_thread(^{
		NSEvent *down = mouse_event(NSEventTypeLeftMouseDown);
		BOOL arrives = key_window() || [front().contentView acceptsFirstMouse:down];
		app_active = YES;
		focus_changed();
		if (!arrives) return;
		[front().contentView mouseDown:down];
		[front().contentView mouseUp:mouse_event(NSEventTypeLeftMouseUp)];
	});
}

void stand_in_right_click(void) {
	on_main_thread(^{
		[front().contentView rightMouseDown:mouse_event(NSEventTypeRightMouseDown)];
		[front().contentView rightMouseUp:mouse_event(NSEventTypeRightMouseUp)];
	});
}

void stand_in_scroll(int lines) { on_main_thread(^{ [front().contentView scrollWheel:wheel_event(lines)]; }); }

void stand_in_shift(bool down) {
	on_main_thread(^{
		NSEvent *event = [NSEvent keyEventWithType:NSEventTypeFlagsChanged location:NSZeroPoint modifierFlags:down ? NSEventModifierFlagShift | NX_DEVICELSHIFTKEYMASK : 0
		                                 timestamp:NSProcessInfo.processInfo.systemUptime windowNumber:front().windowNumber context:nil characters:@""
		               charactersIgnoringModifiers:@"" isARepeat:NO keyCode:kVK_Shift];
		[key_window().firstResponder flagsChanged:event];
	});
}

/** Another main display, for programs that ask CGDisplayBounds, such as the mod BorderlessFullscreen; 0, 0 for the real one again. */
void stand_in_main_display(double width, double height) { on_main_thread(^{ other_size = CGSizeMake(width, height); }); }

static void repeat(int milliseconds, void (^block)(NSWindow *window)) {
	static NSMutableArray *timers;
	if (!timers) timers = [NSMutableArray new];
	on_main_thread(^{
		dispatch_source_t timer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
		dispatch_source_set_timer(timer, DISPATCH_TIME_NOW, milliseconds * NSEC_PER_MSEC, 0);
		dispatch_source_set_event_handler(timer, ^{ if (front()) block(front()); });
		dispatch_resume(timer);
		[timers addObject:timer];
	});
}

/** From now on, macOS changes the size of the window again and again. */
void stand_in_resize_often(int milliseconds) {
	repeat(milliseconds, ^(NSWindow *window) {
		static int i;
		i++;
		[window setContentSize:NSMakeSize(700 + i % 9 * 20, 500 + i % 5 * 20)];
	});
}

/** From now on, the mouse wheel and the buttons send events to whatever window is there. */
void stand_in_mouse_often(int milliseconds) {
	repeat(milliseconds, ^(NSWindow *window) {
		[window.contentView scrollWheel:wheel_event(1)];
		[window.contentView mouseDown:mouse_event(NSEventTypeLeftMouseDown)];
		[window.contentView mouseUp:mouse_event(NSEventTypeLeftMouseUp)];
	});
}

void stand_in_type(const char *text, int key_code) {
	NSString *characters = @(text);
	on_main_thread(^{
		for (NSEventType type = NSEventTypeKeyDown; type <= NSEventTypeKeyUp; type++) {
			NSEvent *event = [NSEvent keyEventWithType:type location:NSZeroPoint modifierFlags:0 timestamp:NSProcessInfo.processInfo.systemUptime
			                              windowNumber:front().windowNumber context:nil characters:characters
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
		NSArray *windows = CFBridgingRelease(CGWindowListCopyWindowInfo(kCGWindowListOptionIncludingWindow, (CGWindowID)front().windowNumber));
		if (windows.count) level = [windows[0][(id)kCGWindowLayer] intValue];
	});
	return level;
}

double stand_in_mouse_x(void) { return mouse.x; }
double stand_in_mouse_y(void) { return screen_height() - mouse.y; }

bool stand_in_pointer_visible(void) {
	__block bool visible = true;
	on_main_thread(^{
		if (hides > 0) visible = false;
		if (hides > 0 || !pointer) return;
		visible = false;
		NSBitmapImageRep *bitmap = [NSBitmapImageRep imageRepWithData:pointer.image.TIFFRepresentation];
		for (NSInteger y = 0; y < bitmap.pixelsHigh; y++)
			for (NSInteger x = 0; x < bitmap.pixelsWide; x++)
				if ([bitmap colorAtX:x y:y].alphaComponent > 0) visible = true;
	});
	return visible;
}
