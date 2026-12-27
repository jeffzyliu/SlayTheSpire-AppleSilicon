// A stand-in for libsteam_api: it answers the few calls that the mod launcher and the mod uploader make, and writes them to the
// file $STAND_IN_LOG. Every other call stops the program. The libraries under test cannot tell it from the real one.
#include <mutex>
#include <string>
#include <utility>
#include <cinttypes>
#include <cstdarg>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include "steam_api.h"

namespace {

// More than 32 bits, so that a value cut short on the way through Java shows.
const PublishedFileId_t new_item = 0x1122334455667788;
const UGCUpdateHandle_t update_handle = 0x7766554433221100;
const SteamAPICall_t create_call = 0x0102030405060708, submit_call = 0x0203040506070809;
const uint64 account = 0x0110000100000001;

std::mutex mutex;
struct { SteamAPICall_t call; CCallbackBase *receiver; bool due; } results[] = {{create_call}, {submit_call}};

__attribute__((format(printf, 1, 2))) void note(const char *format, ...) {
	static FILE *file = fopen(getenv("STAND_IN_LOG"), "w");
	va_list values;
	va_start(values, format);
	vfprintf(file, format, values);
	va_end(values);
	fputc('\n', file);
	fflush(file);
}

// An interface of Steam is an object with a table of virtual functions. This table is made by hand, because a class
// would have to define all of the hundreds of functions.
struct Interface { void **table; std::string version; };

template <int slot> void unexpected(Interface *self) {
	note("unexpected call: function %d of %s", slot, self->version.c_str());
	abort();
}

template <size_t... slots> Interface *new_interface(const char *version, std::index_sequence<slots...>) {
	return new Interface{new void *[sizeof...(slots)]{(void *)unexpected<slots>...}, version};
}

// The place of a virtual function in the table: how the C++ ABI stores a pointer to it differs between the processors.
template <typename Member> size_t slot(Member member) {
	uintptr_t word;
	memcpy(&word, &member, sizeof word);
#ifdef __x86_64__
	word -= 1;
#endif
	return word / sizeof(void *);
}

Interface *get_interface(Interface *, HSteamUser, HSteamPipe, const char *version);
Interface *get_utils(Interface *, HSteamPipe, const char *version) { return get_interface(nullptr, 0, 0, version); }

CSteamID get_account(Interface *) { return CSteamID(account); }

bool get_item_install_info(Interface *, PublishedFileId_t item, uint64 *size, char *folder, uint32 folder_size, uint32 *time) {
	note("GetItemInstallInfo %" PRIu64, item);
	*size = 5000000000;
	*time = 1700000000;
	snprintf(folder, folder_size, "%s", getenv("STAND_IN_FOLDER"));
	return true;
}

SteamAPICall_t due(int index) {
	std::lock_guard<std::mutex> lock(mutex);
	results[index].due = true;
	return results[index].call;
}

SteamAPICall_t create_item(Interface *, AppId_t app, EWorkshopFileType type) {
	note("CreateItem %u %d", app, type);
	return due(0);
}

UGCUpdateHandle_t start_item_update(Interface *, AppId_t app, PublishedFileId_t item) {
	note("StartItemUpdate %u %#" PRIx64, app, item);
	return update_handle;
}

template <int what> bool set_text(Interface *, UGCUpdateHandle_t handle, const char *text) {
	static const char *const names[] = {"Title", "Description", "Content", "Preview"};
	note("SetItem%s %#" PRIx64 " %s", names[what], handle, text);
	return true;
}

bool set_visibility(Interface *, UGCUpdateHandle_t handle, ERemoteStoragePublishedFileVisibility visibility) {
	note("SetItemVisibility %#" PRIx64 " %d", handle, visibility);
	return true;
}

bool set_tags(Interface *, UGCUpdateHandle_t handle, const SteamParamStringArray_t *tags) {
	note("SetItemTags %#" PRIx64 " %d", handle, tags->m_nNumStrings);
	for (int i = 0; i < tags->m_nNumStrings; i++) note("  %s", tags->m_ppStrings[i]);
	return true;
}

SteamAPICall_t submit_item_update(Interface *, UGCUpdateHandle_t handle, const char *change_note) {
	note("SubmitItemUpdate %#" PRIx64 " %s", handle, change_note);
	return due(1);
}

// Not in the log: a timer of the uploader calls it, a different number of times in each run.
EItemUpdateStatus get_update_progress(Interface *, UGCUpdateHandle_t, uint64 *done, uint64 *total) {
	*done = 1;
	*total = 2;
	return k_EItemUpdateStatusUploadingContent;
}

Interface *get_interface(Interface *, HSteamUser, HSteamPipe, const char *version) {
	Interface *result = new_interface(version, std::make_index_sequence<200>());
	void **table = result->table;
	if (!strcmp(version, STEAMCLIENT_INTERFACE_VERSION)) {
		// all getters but that of ISteamUtils take the same arguments
		for (size_t i = 0; i < 60; i++) table[i] = (void *)get_interface;
		table[slot(&ISteamClient::GetISteamUtils)] = (void *)get_utils;
	} else if (!strcmp(version, STEAMUSER_INTERFACE_VERSION)) {
		table[slot(&ISteamUser::GetSteamID)] = (void *)get_account;
	} else if (!strcmp(version, STEAMAPPS_INTERFACE_VERSION)) {
		table[slot(&ISteamApps::GetAppOwner)] = (void *)get_account;
	} else if (!strcmp(version, STEAMUGC_INTERFACE_VERSION)) {
		table[slot(&ISteamUGC::GetItemInstallInfo)] = (void *)get_item_install_info;
		table[slot(&ISteamUGC::CreateItem)] = (void *)create_item;
		table[slot(&ISteamUGC::StartItemUpdate)] = (void *)start_item_update;
		table[slot(&ISteamUGC::SetItemTitle)] = (void *)set_text<0>;
		table[slot(&ISteamUGC::SetItemDescription)] = (void *)set_text<1>;
		table[slot(&ISteamUGC::SetItemContent)] = (void *)set_text<2>;
		table[slot(&ISteamUGC::SetItemPreview)] = (void *)set_text<3>;
		table[slot(&ISteamUGC::SetItemVisibility)] = (void *)set_visibility;
		table[slot(&ISteamUGC::SetItemTags)] = (void *)set_tags;
		table[slot(&ISteamUGC::SubmitItemUpdate)] = (void *)submit_item_update;
		table[slot(&ISteamUGC::GetItemUpdateProgress)] = (void *)get_update_progress;
	}
	return result;
}

} // namespace

S_API bool S_CALLTYPE SteamAPI_Init() { note("Init"); return true; }
S_API void S_CALLTYPE SteamAPI_Shutdown() { note("Shutdown"); }
S_API bool S_CALLTYPE SteamAPI_RestartAppIfNecessary(uint32) { return false; }
S_API void S_CALLTYPE SteamAPI_ReleaseCurrentThreadMemory() {}
S_API bool S_CALLTYPE SteamAPI_IsSteamRunning() { return true; }
S_API HSteamPipe S_CALLTYPE SteamAPI_GetHSteamPipe() { return 1; }
S_API HSteamUser S_CALLTYPE SteamAPI_GetHSteamUser() { return 1; }
S_API void *S_CALLTYPE SteamInternal_CreateInterface(const char *version) { return get_interface(nullptr, 0, 0, version); }

S_API void *S_CALLTYPE SteamInternal_ContextInit(void *data) {
	struct Context { void (*init)(void *); uintptr_t done; char context[1]; } *context = (Context *)data;
	std::lock_guard<std::mutex> lock(mutex);
	if (!context->done) {
		context->init(context->context);
		context->done = 1;
	}
	return context->context;
}

S_API void S_CALLTYPE SteamAPI_RegisterCallback(CCallbackBase *, int) {}
S_API void S_CALLTYPE SteamAPI_UnregisterCallback(CCallbackBase *) {}

S_API void S_CALLTYPE SteamAPI_RegisterCallResult(CCallbackBase *receiver, SteamAPICall_t call) {
	std::lock_guard<std::mutex> lock(mutex);
	for (auto &result : results) if (result.call == call) { result.receiver = receiver; return; }
	note("unexpected call number %#" PRIx64, call);
	abort();
}

S_API void S_CALLTYPE SteamAPI_UnregisterCallResult(CCallbackBase *, SteamAPICall_t) {}

S_API void S_CALLTYPE SteamAPI_RunCallbacks() {
	CCallbackBase *created = nullptr, *submitted = nullptr;
	{
		std::lock_guard<std::mutex> lock(mutex);
		if (results[0].due && results[0].receiver) { created = results[0].receiver; results[0].due = false; }
		if (results[1].due && results[1].receiver) { submitted = results[1].receiver; results[1].due = false; }
	}
	if (created) {
		CreateItemResult_t answer = {};
		answer.m_eResult = k_EResultOK;
		answer.m_nPublishedFileId = new_item;
		created->Run(&answer, false, create_call);
	}
	if (submitted) {
		// a failure: after a success, the uploader opens a page in the real Steam
		SubmitItemUpdateResult_t answer = {};
		answer.m_eResult = k_EResultLimitExceeded;
		submitted->Run(&answer, false, submit_call);
	}
}

// only for the symbols; nothing under test calls them
#define UNUSED(name) S_API void name() { note("unexpected call: " #name); abort(); }
extern "C" {
UNUSED(SteamGameServer_BSecure)
UNUSED(SteamGameServer_GetHSteamPipe)
UNUSED(SteamGameServer_GetHSteamUser)
UNUSED(SteamGameServer_GetSteamID)
UNUSED(SteamGameServer_RunCallbacks)
UNUSED(SteamGameServer_Shutdown)
UNUSED(SteamInternal_GameServer_Init)
}
