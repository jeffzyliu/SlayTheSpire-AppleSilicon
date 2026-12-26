// Test only: loaded into the game with DYLD_INSERT_LIBRARIES, for tests of the controller library.
// 1. It tells the program that its window has the focus. LWJGL and the controller library ask for that; so the test needs no focus.
// 2. If $FAKE_CONTROLLER is set, it takes the place of the IOKit functions that the controller library calls and shows it one
//    game controller. What that does comes from the file $FAKE_CONTROLLER, one event per line: "b BUTTON 0|1" or "a AXIS VALUE".
//    Everything about other devices goes to the real IOKit.
#import <AppKit/AppKit.h>
#import <dlfcn.h>
#import <mach-o/dyld.h>
#import <mach-o/loader.h>
#import <mach-o/nlist.h>
#import <objc/runtime.h>
#import <CoreFoundation/CoreFoundation.h>
#import <IOKit/IOCFPlugIn.h>
#import <IOKit/IOKitLib.h>
#import <IOKit/hid/IOHIDKeys.h>
#import <IOKit/hid/IOHIDLib.h>

enum { ITERATOR = 0x7fa4e001, DEVICE = 0x7fa4e002, BUTTONS = 12, AXES = 4, FIRST_BUTTON = 10, FIRST_AXIS = 100 };
static const int axis_range[AXES][2] = {{0, 255}, {0, 65535}, {-32768, 32767}, {-127, 127}};
static const int axis_usage[AXES] = {kHIDUsage_GD_X, kHIDUsage_GD_Y, kHIDUsage_GD_Z, kHIDUsage_GD_Rz};
static bool device_taken;

#define INTERPOSE(mine, original) \
	__attribute__((used, section("__DATA,__interpose"))) static const struct { const void *a, *b; } interpose_##original = {(const void *)mine, (const void *)original}

static int number(CFDictionaryRef dictionary, CFStringRef key) {
	int value = 0;
	CFNumberRef ref = CFDictionaryGetValue(dictionary, key);
	if (ref) CFNumberGetValue(ref, kCFNumberIntType, &value);
	return value;
}

static void set_number(CFMutableDictionaryRef dictionary, CFStringRef key, int value) {
	CFNumberRef ref = CFNumberCreate(NULL, kCFNumberIntType, &value);
	CFDictionarySetValue(dictionary, key, ref);
	CFRelease(ref);
}

static void add_element(CFMutableArrayRef elements, int cookie, int page, int usage, int min, int max) {
	CFMutableDictionaryRef element = CFDictionaryCreateMutable(NULL, 0, &kCFTypeDictionaryKeyCallBacks, &kCFTypeDictionaryValueCallBacks);
	set_number(element, CFSTR(kIOHIDElementCookieKey), cookie);
	set_number(element, CFSTR(kIOHIDElementUsagePageKey), page);
	set_number(element, CFSTR(kIOHIDElementUsageKey), usage);
	set_number(element, CFSTR(kIOHIDElementMinKey), min);
	set_number(element, CFSTR(kIOHIDElementMaxKey), max);
	CFArrayAppendValue(elements, element);
	CFRelease(element);
}

static CFArrayRef create_elements(void) {
	CFMutableArrayRef elements = CFArrayCreateMutable(NULL, 0, &kCFTypeArrayCallBacks);
	for (int i = 0; i < AXES; i++) add_element(elements, FIRST_AXIS + i, kHIDPage_GenericDesktop, axis_usage[i], axis_range[i][0], axis_range[i][1]);
	for (int i = 0; i < BUTTONS; i++) add_element(elements, FIRST_BUTTON + i, kHIDPage_Button, i + 1, 0, 1);
	add_element(elements, 200, kHIDPage_GenericDesktop, kHIDUsage_GD_Hatswitch, 0, 7);
	return elements;
}

// --- the interfaces that the plug-in of a real device gives out ---

static HRESULT same_object(void *self, REFIID iid, LPVOID *result);
static ULONG count(void *self) { return 1; }
static IOReturn ok(void *self) { return kIOReturnSuccess; }
static IOReturn open_device(void *self, IOOptionBits options) { return kIOReturnSuccess; }
static IOReturn create_queue(void *self, UInt32 flags, UInt32 depth) { return kIOReturnSuccess; }
static IOReturn add_to_queue(void *self, IOHIDElementCookie cookie, UInt32 flags) { return kIOReturnSuccess; }

static IOReturn copy_elements(void *self, CFDictionaryRef matching, CFArrayRef *elements) {
	*elements = create_elements();
	return kIOReturnSuccess;
}

static IOReturn next_event(void *self, IOHIDEventStruct *event, AbsoluteTime max_time, UInt32 timeout) {
	static FILE *file;
	char kind;
	int index, value;
	if (!file && !(file = fopen(getenv("FAKE_CONTROLLER"), "r"))) return kIOReturnUnderrun;
	clearerr(file);
	if (fscanf(file, " %c %d %d", &kind, &index, &value) != 3) return kIOReturnUnderrun;
	*event = (IOHIDEventStruct) {
		.type = kind == 'b' ? kIOHIDElementTypeInput_Button : kIOHIDElementTypeInput_Misc,
		.elementCookie = (IOHIDElementCookie)((kind == 'b' ? FIRST_BUTTON : FIRST_AXIS) + index),
		.value = value,
	};
	return kIOReturnSuccess;
}

static IOHIDQueueInterface queue_functions = {
	.AddRef = count, .Release = count, .create = create_queue, .dispose = ok, .addElement = add_to_queue, .start = ok, .stop = ok,
	.getNextEvent = next_event,
};
static IOHIDQueueInterface *queue = &queue_functions;
static IOHIDQueueInterface **new_queue(void *self) { return &queue; }

static IOHIDDeviceInterface122 device_functions = {
	.QueryInterface = same_object, .AddRef = count, .Release = count, .open = open_device, .close = ok, .allocQueue = new_queue,
	.copyMatchingElements = copy_elements,
};
static IOHIDDeviceInterface122 *device = &device_functions;
static HRESULT same_object(void *self, REFIID iid, LPVOID *result) { *result = &device; return S_OK; }

static IOCFPlugInInterface plugin_functions = {.QueryInterface = same_object, .AddRef = count, .Release = count};
static IOCFPlugInInterface *plugin = &plugin_functions;

// --- the functions of IOKit ---

static kern_return_t matching_services(mach_port_t port, CFDictionaryRef matching, io_iterator_t *iterator) {
	CFStringRef class_name = CFDictionaryGetValue(matching, CFSTR(kIOProviderClassKey));
	int usage = number(matching, CFSTR(kIOHIDPrimaryUsageKey));
	bool controllers = getenv("FAKE_CONTROLLER") && class_name && CFEqual(class_name, CFSTR(kIOHIDDeviceKey))
		&& number(matching, CFSTR(kIOHIDPrimaryUsagePageKey)) == kHIDPage_GenericDesktop
		&& (usage == kHIDUsage_GD_GamePad || usage == kHIDUsage_GD_Joystick);
	if (!controllers) return IOServiceGetMatchingServices(port, matching, iterator);
	CFRelease(matching);
	*iterator = usage == kHIDUsage_GD_GamePad ? ITERATOR : 0;
	device_taken = false;
	return KERN_SUCCESS;
}

static io_object_t iterator_next(io_iterator_t iterator) {
	if (iterator != ITERATOR) return IOIteratorNext(iterator);
	if (device_taken) return 0;
	device_taken = true;
	return DEVICE;
}

static kern_return_t create_properties(io_registry_entry_t entry, CFMutableDictionaryRef *properties, CFAllocatorRef allocator, IOOptionBits options) {
	if (entry != DEVICE) return IORegistryEntryCreateCFProperties(entry, properties, allocator, options);
	CFArrayRef elements = create_elements();
	*properties = CFDictionaryCreateMutable(NULL, 0, &kCFTypeDictionaryKeyCallBacks, &kCFTypeDictionaryValueCallBacks);
	CFDictionarySetValue(*properties, CFSTR(kIOHIDManufacturerKey), CFSTR("Harness"));
	CFDictionarySetValue(*properties, CFSTR(kIOHIDProductKey), CFSTR("360 Controller"));
	CFDictionarySetValue(*properties, CFSTR(kIOHIDElementKey), elements);
	CFRelease(elements);
	return KERN_SUCCESS;
}

static kern_return_t create_plugin(io_service_t service, CFUUIDRef type, CFUUIDRef interface, IOCFPlugInInterface ***result, SInt32 *score) {
	if (service != DEVICE) return IOCreatePlugInInterfaceForService(service, type, interface, result, score);
	*result = &plugin;
	return KERN_SUCCESS;
}

static kern_return_t destroy_plugin(IOCFPlugInInterface **interface) {
	return interface == &plugin ? KERN_SUCCESS : IODestroyPlugInInterface(interface);
}

static kern_return_t release(io_object_t object) {
	return object == ITERATOR || object == DEVICE ? KERN_SUCCESS : IOObjectRelease(object);
}

// --- the focus ---

@implementation NSWindow (Harness)
- (BOOL)harnessIsKeyWindow { return YES; }
@end

@implementation NSApplication (Harness)
- (NSWindow *)harnessKeyWindow { return [self harnessKeyWindow] ?: [[self windows] firstObject]; }
@end

static void exchange(Class class, SEL original, SEL mine) {
	method_exchangeImplementations(class_getInstanceMethod(class, original), class_getInstanceMethod(class, mine));
}

__attribute__((constructor)) static void pretend_focus(void) {
	exchange([NSWindow class], @selector(isKeyWindow), @selector(harnessIsKeyWindow));
	exchange([NSApplication class], @selector(keyWindow), @selector(harnessKeyWindow));
}

INTERPOSE(matching_services, IOServiceGetMatchingServices);
INTERPOSE(iterator_next, IOIteratorNext);
INTERPOSE(create_properties, IORegistryEntryCreateCFProperties);
INTERPOSE(create_plugin, IOCreatePlugInInterfaceForService);
INTERPOSE(destroy_plugin, IODestroyPlugInInterface);
INTERPOSE(release, IOObjectRelease);

#ifdef __x86_64__
// The controller library in the stock app is linked for macOS 10.5, and dyld does not interpose in a library that old.
// So put the functions into its table of imported symbols.
static void redirect(const struct mach_header *header, intptr_t slide) {
	const struct { const char *name; void *mine; } functions[] = {
		{"_IOServiceGetMatchingServices", matching_services}, {"_IOIteratorNext", iterator_next},
		{"_IORegistryEntryCreateCFProperties", create_properties}, {"_IOCreatePlugInInterfaceForService", create_plugin},
		{"_IODestroyPlugInInterface", destroy_plugin}, {"_IOObjectRelease", release},
	};
	Dl_info info;
	if (!dladdr(header, &info) || !strstr(info.dli_fname, "libgdx-controllers-desktop64")) return;
	const struct symtab_command *symtab = NULL;
	const struct dysymtab_command *dysymtab = NULL;
	const char *linkedit = NULL;
	const struct load_command *command = (const void *)((const struct mach_header_64 *)header + 1);
	for (uint32_t i = 0; i < header->ncmds; i++, command = (const void *)((const char *)command + command->cmdsize)) {
		const struct segment_command_64 *segment = (const void *)command;
		if (command->cmd == LC_SYMTAB) symtab = (const void *)command;
		if (command->cmd == LC_DYSYMTAB) dysymtab = (const void *)command;
		if (command->cmd == LC_SEGMENT_64 && !strcmp(segment->segname, SEG_LINKEDIT)) linkedit = (const char *)(slide + segment->vmaddr - segment->fileoff);
	}
	const struct nlist_64 *symbols = (const void *)(linkedit + symtab->symoff);
	const uint32_t *indirect = (const void *)(linkedit + dysymtab->indirectsymoff);
	command = (const void *)((const struct mach_header_64 *)header + 1);
	for (uint32_t i = 0; i < header->ncmds; i++, command = (const void *)((const char *)command + command->cmdsize)) {
		if (command->cmd != LC_SEGMENT_64) continue;
		const struct segment_command_64 *segment = (const void *)command;
		const struct section_64 *section = (const void *)(segment + 1);
		for (uint32_t j = 0; j < segment->nsects; j++, section++) {
			uint32_t type = section->flags & SECTION_TYPE;
			if (type != S_LAZY_SYMBOL_POINTERS && type != S_NON_LAZY_SYMBOL_POINTERS) continue;
			void **pointers = (void **)(slide + section->addr);
			for (size_t k = 0; k < section->size / sizeof(void *); k++) {
				uint32_t index = indirect[section->reserved1 + k];
				if (index & (INDIRECT_SYMBOL_LOCAL | INDIRECT_SYMBOL_ABS)) continue;
				const char *name = linkedit + symtab->stroff + symbols[index].n_un.n_strx;
				for (size_t f = 0; f < sizeof functions / sizeof *functions; f++) if (!strcmp(name, functions[f].name)) pointers[k] = functions[f].mine;
			}
		}
	}
}

__attribute__((constructor)) static void redirect_old_library(void) { _dyld_register_func_for_add_image(redirect); }
#endif
