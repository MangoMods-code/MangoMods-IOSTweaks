#import "Il2Cpp.h"
#include <dlfcn.h>
#include <mach-o/dyld.h>
#include <cstdio>
#include <cstring>

namespace il2cpp {
#define X(ret, name, args) ret(*name) args = nullptr;
IL2CPP_API(X)
#undef X

bool resolve() {
  static bool ok = false;
  if (ok) return true;
#define X(ret, name, args)                                         \
  name = (ret(*) args)dlsym(RTLD_DEFAULT, "il2cpp_" #name);        \
  if (!name) return false;
  IL2CPP_API(X)
#undef X
  ok = true;
  return true;
}

void attach() {
  if (resolve()) thread_attach(domain_get());
}

uintptr_t unityBase() {
  static uintptr_t base = 0;
  if (base) return base;
  for (uint32_t i = 0; i < _dyld_image_count(); i++) {
    const char *n = _dyld_get_image_name(i);
    if (n && strstr(n, "/UnityFramework.framework/UnityFramework")) {
      base = (uintptr_t)_dyld_get_image_header(i);
      break;
    }
  }
  return base;
}

static bool imageNameMatches(const char *have, const char *want) {
  if (strcmp(have, want) == 0) return true;
  size_t wl = strlen(want);
  return strncmp(have, want, wl) == 0 && strcmp(have + wl, ".dll") == 0;
}

const void *findImage(const char *name) {
  if (!resolve()) return nullptr;
  size_t n = 0;
  const void **asms = domain_get_assemblies(domain_get(), &n);
  for (size_t i = 0; i < n; i++) {
    const void *img = assembly_get_image(asms[i]);
    if (img && imageNameMatches(image_get_name(img), name)) return img;
  }
  return nullptr;
}

void *findClass(const char *image, const char *ns, const char *name) {
  const void *img = findImage(image);
  return img ? class_from_name(img, ns ? ns : "", name) : nullptr;
}

static void writeTypeName(FILE *f, const void *type) {
  char *tn = type ? type_get_name(type) : nullptr;
  fputs(tn ? tn : "?", f);
  if (tn) il2cpp::free(tn);
}

NSString *dumpToDocuments(NSError **error) {
  if (!resolve()) {
    if (error) *error = [NSError errorWithDomain:@"ModMenu" code:1 userInfo:@{NSLocalizedDescriptionKey : @"il2cpp not loaded"}];
    return nil;
  }
  attach();
  NSString *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
  NSString *path = [docs stringByAppendingPathComponent:@"il2cpp_dump.txt"];
  FILE *f = fopen(path.fileSystemRepresentation, "w");
  if (!f) {
    if (error) *error = [NSError errorWithDomain:@"ModMenu" code:2 userInfo:@{NSLocalizedDescriptionKey : @"cannot open dump file"}];
    return nil;
  }
  uintptr_t base = unityBase();
  fprintf(f, "// UnityFramework base: 0x%lx (RVAs below are relative to it)\n", (unsigned long)base);

  size_t nAsm = 0;
  const void **asms = domain_get_assemblies(domain_get(), &nAsm);
  for (size_t a = 0; a < nAsm; a++) {
    const void *img = assembly_get_image(asms[a]);
    fprintf(f, "\n// ===== Image: %s =====\n", image_get_name(img));
    size_t nCls = image_get_class_count(img);
    for (size_t c = 0; c < nCls; c++) {
      void *k = image_get_class(img, c);
      if (!k) continue;
      const char *ns = class_get_namespace(k);
      fprintf(f, "\nclass %s%s%s", ns && *ns ? ns : "", ns && *ns ? "." : "", class_get_name(k));
      if (void *p = class_get_parent(k)) fprintf(f, " : %s", class_get_name(p));
      fputs(" {\n", f);

      void *it = nullptr;
      while (void *fld = class_get_fields(k, &it)) {
        bool isStatic = field_get_flags(fld) & 0x10;
        fputs(isStatic ? "  static " : "  ", f);
        writeTypeName(f, field_get_type(fld));
        fprintf(f, " %s; // 0x%zx\n", field_get_name(fld), field_get_offset(fld));
      }

      it = nullptr;
      while (const void *m = class_get_methods(k, &it)) {
        uint32_t iflags = 0;
        bool isStatic = method_get_flags(m, &iflags) & 0x10;
        uintptr_t ptr = *(const uintptr_t *)m; // MethodInfo::methodPointer is the first field
        fputs(isStatic ? "  static " : "  ", f);
        writeTypeName(f, method_get_return_type(m));
        fprintf(f, " %s(", method_get_name(m));
        uint32_t pc = method_get_param_count(m);
        for (uint32_t i = 0; i < pc; i++) {
          if (i) fputs(", ", f);
          writeTypeName(f, method_get_param(m, i));
        }
        if (ptr && base) fprintf(f, "); // RVA 0x%lx\n", (unsigned long)(ptr - base));
        else fputs(");\n", f);
      }
      fputs("}\n", f);
    }
  }
  fclose(f);
  return path;
}
} // namespace il2cpp
