// Game-agnostic mods for any Unity IL2CPP game + the entry point.
#import "Il2Cpp.h"
#import "Menu.h"
#include <vector>
#include <fcntl.h>
#include <unistd.h>
#include <cstdio>

#pragma mark - Generic Unity mods

static void SetTimeScale(float scale) {
  il2cpp::attach();
  void *timeCls = il2cpp::findClass("UnityEngine.CoreModule", "UnityEngine", "Time");
  if (!timeCls) { MMToast(@"UnityEngine.Time not found"); return; }
  const void *setter = il2cpp::class_get_method_from_name(timeCls, "set_timeScale", 1);
  if (!setter) { MMToast(@"set_timeScale not found"); return; }
  void *args[] = {&scale};
  void *exc = nullptr;
  il2cpp::runtime_invoke(setter, nullptr, args, &exc);
  MMToast(exc ? @"set_timeScale threw" : [NSString stringWithFormat:@"timeScale = %.1fx", scale]);
}

#pragma mark - Config-driven mods (ModMenu.json in bundle, or Documents/mods.json)

// Calls a (static or singleton-instance) method with primitive args.
static NSString *RunEntry(NSDictionary *e) {
  il2cpp::attach();
  NSString *image = e[@"image"] ?: @"Assembly-CSharp";
  NSString *ns = e[@"namespace"] ?: @"";
  NSString *cls = e[@"class"];
  void *klass = il2cpp::findClass(image.UTF8String, ns.UTF8String, cls.UTF8String);
  if (!klass) return [NSString stringWithFormat:@"class %@ not found", e[@"class"]];

  void *obj = nullptr;
  void *exc = nullptr;
  if (NSString *getter = e[@"instance"]) { // e.g. "get_Instance"
    const void *g = il2cpp::class_get_method_from_name(klass, getter.UTF8String, 0);
    if (!g) return [NSString stringWithFormat:@"%@ not found", getter];
    obj = il2cpp::runtime_invoke(g, nullptr, nullptr, &exc);
    if (exc || !obj) return @"instance getter failed (null / exception)";
  } else if (NSString *field = e[@"instanceField"]) { // static field holding the singleton
    void *f = il2cpp::class_get_field_from_name(klass, field.UTF8String);
    if (!f) return [NSString stringWithFormat:@"field %@ not found", field];
    il2cpp::field_static_get_value(f, &obj);
    if (!obj) return @"singleton field is null";
  }

  NSArray<NSDictionary *> *args = e[@"args"] ?: @[];
  const void *m = il2cpp::class_get_method_from_name(klass, [e[@"method"] UTF8String], (int)args.count);
  if (!m) return [NSString stringWithFormat:@"%@(%lu args) not found", e[@"method"], (unsigned long)args.count];

  union Val { int32_t i; int64_t l; float f; double d; uint8_t b; };
  std::vector<Val> vals(args.count);
  std::vector<void *> ptrs(args.count);
  for (NSUInteger i = 0; i < args.count; i++) {
    NSString *t = args[i][@"type"];
    NSNumber *v = args[i][@"value"];
    if ([t isEqualToString:@"float"]) vals[i].f = v.floatValue;
    else if ([t isEqualToString:@"double"]) vals[i].d = v.doubleValue;
    else if ([t isEqualToString:@"long"]) vals[i].l = v.longLongValue;
    else if ([t isEqualToString:@"bool"]) vals[i].b = v.boolValue;
    else vals[i].i = v.intValue;
    ptrs[i] = &vals[i];
  }
  il2cpp::runtime_invoke(m, obj, ptrs.empty() ? nullptr : ptrs.data(), &exc);
  return exc ? @"method threw an exception" : nil;
}

static void RegisterConfigMods(void) {
  NSString *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
  NSString *path = [docs stringByAppendingPathComponent:@"mods.json"];
  if (![NSFileManager.defaultManager fileExistsAtPath:path])
    path = [NSBundle.mainBundle pathForResource:@"ModMenu" ofType:@"json"];
  if (!path) return;
  NSData *data = [NSData dataWithContentsOfFile:path];
  NSDictionary *root = data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
  for (NSDictionary *e in root[@"mods"]) {
    if (![e isKindOfClass:NSDictionary.class] || !e[@"class"] || !e[@"method"]) continue;
    MMAddButton(e[@"section"] ?: @"Mods", e[@"label"] ?: e[@"method"], ^{
      NSString *err = RunEntry(e);
      MMToast(err ?: [NSString stringWithFormat:@"%@ ✓", e[@"label"] ?: e[@"method"]]);
    });
  }
}

#pragma mark - Entry point

static void Boot(int attempt) {
  if (!il2cpp::resolve()) {
    if (attempt < 30) {
      dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), dispatch_get_main_queue(), ^{ Boot(attempt + 1); });
    }
    return;
  }
  MMAddSlider(@"Unity", @"Game speed", 0.5, 10, 1, ^(float v) { SetTimeScale(v); });
  MMAddButton(@"Tools", @"Dump IL2CPP to Documents", ^{
    MMToast(@"Dumping… (can take ~10s)");
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
      NSError *err = nil;
      NSString *p = il2cpp::dumpToDocuments(&err);
      MMToast(p ? @"Saved Documents/il2cpp_dump.txt" : err.localizedDescription);
    });
  });
  MM_RegisterGameMods();
  RegisterConfigMods();
  MMInstall();
}

// Mirror stdout/stderr (NSLog, Unity Debug.Log, SDK logs) into Documents/console.log
// so launch problems can be diagnosed without a Mac. Truncated on every launch.
static void CaptureConsole(void) {
  NSString *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
  NSString *path = [docs stringByAppendingPathComponent:@"console.log"];
  int fd = open(path.fileSystemRepresentation, O_WRONLY | O_CREAT | O_TRUNC, 0644);
  if (fd < 0) return;
  dup2(fd, STDOUT_FILENO);
  dup2(fd, STDERR_FILENO);
  close(fd);
  setvbuf(stdout, nullptr, _IOLBF, 0);
  setvbuf(stderr, nullptr, _IONBF, 0);
  NSDictionary *info = NSBundle.mainBundle.infoDictionary;
  fprintf(stderr, "=== ModMenu console capture: %s %s (%s) iOS %s, %s ===\n",
          [info[@"CFBundleIdentifier"] UTF8String], [info[@"CFBundleShortVersionString"] UTF8String],
          [info[@"CFBundleVersion"] UTF8String], UIDevice.currentDevice.systemVersion.UTF8String,
          NSDate.date.description.UTF8String);
}

__attribute__((constructor)) static void ModMenuInit(void) {
  CaptureConsole();
  __block id token = [NSNotificationCenter.defaultCenter
      addObserverForName:UIApplicationDidBecomeActiveNotification
                  object:nil
                   queue:NSOperationQueue.mainQueue
              usingBlock:^(NSNotification *n) {
                [NSNotificationCenter.defaultCenter removeObserver:token];
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ Boot(0); });
              }];
}
