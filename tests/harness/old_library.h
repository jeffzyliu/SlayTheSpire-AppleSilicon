// The Intel libraries of the stock app are linked for a macOS so old that dyld does not interpose in them. This puts functions into the
// table of imported symbols of such a library instead. Call it for each library that dyld loads; see _dyld_register_func_for_add_image.
#ifdef __x86_64__
#import <dlfcn.h>
#import <mach-o/dyld.h>
#import <mach-o/loader.h>
#import <mach-o/nlist.h>
#import <stdint.h>
#import <string.h>

struct replacement { const char *symbol; void *mine; };

static void replace_imports(const struct mach_header *header, intptr_t slide, const char *library, const struct replacement *replacements, size_t count) {
	Dl_info info;
	if (!dladdr(header, &info) || !strstr(info.dli_fname, library)) return;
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
				for (size_t r = 0; r < count; r++) if (!strcmp(name, replacements[r].symbol)) pointers[k] = replacements[r].mine;
			}
		}
	}
}
#endif
