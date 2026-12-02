// Minimal IL2CPP runtime API bindings, resolved at runtime with dlsym.
// These exports exist in every Unity IL2CPP build (UnityFramework on iOS),
// so nothing here depends on a specific game or Unity version.
#pragma once
#include <cstddef>
#include <cstdint>
#import <Foundation/Foundation.h>

#define IL2CPP_API(X)                                                         \
  X(void *, domain_get, ())                                                   \
  X(void *, thread_attach, (void *))                                          \
  X(const void **, domain_get_assemblies, (const void *, size_t *))           \
  X(const void *, assembly_get_image, (const void *))                         \
  X(const char *, image_get_name, (const void *))                             \
  X(size_t, image_get_class_count, (const void *))                            \
  X(void *, image_get_class, (const void *, size_t))                          \
  X(const char *, class_get_name, (void *))                                   \
  X(const char *, class_get_namespace, (void *))                              \
  X(void *, class_get_parent, (void *))                                       \
  X(const void *, class_get_methods, (void *, void **))                       \
  X(const void *, class_get_method_from_name, (void *, const char *, int))    \
  X(void *, class_get_fields, (void *, void **))                              \
  X(void *, class_get_field_from_name, (void *, const char *))                \
  X(void *, class_from_name, (const void *, const char *, const char *))      \
  X(const char *, method_get_name, (const void *))                            \
  X(uint32_t, method_get_param_count, (const void *))                         \
  X(const void *, method_get_param, (const void *, uint32_t))                 \
  X(const void *, method_get_return_type, (const void *))                     \
  X(uint32_t, method_get_flags, (const void *, uint32_t *))                   \
  X(const char *, field_get_name, (void *))                                   \
  X(size_t, field_get_offset, (void *))                                       \
  X(const void *, field_get_type, (void *))                                   \
  X(int, field_get_flags, (void *))                                           \
  X(void, field_static_get_value, (void *, void *))                           \
  X(void, field_static_set_value, (void *, void *))                           \
  X(char *, type_get_name, (const void *))                                    \
  X(void *, runtime_invoke, (const void *, void *, void **, void **))         \
  X(void, free, (void *))

namespace il2cpp {
#define X(ret, name, args) extern ret(*name) args;
IL2CPP_API(X)
#undef X

// Resolve all exports. Returns false until UnityFramework is loaded.
bool resolve();
// Attach the calling thread to the IL2CPP domain (safe to call repeatedly).
void attach();
// Load address of UnityFramework's Mach-O header (for RVA math).
uintptr_t unityBase();
// Find an image by name, with or without ".dll" ("Assembly-CSharp").
const void *findImage(const char *name);
void *findClass(const char *image, const char *ns, const char *name);
// Dump every class/field/method (+ RVAs) to Documents/il2cpp_dump.txt.
NSString *dumpToDocuments(NSError **error);
} // namespace il2cpp
