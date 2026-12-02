// Fallout Shelter specific mods.
// Real cheats need class/method names from the IL2CPP dump: run the app once,
// tap "Dump IL2CPP to Documents", pull il2cpp_dump.txt, then add entries to
// mods.json (no rebuild needed) or hard-code them here.
#import "Menu.h"

extern "C" void MM_RegisterGameMods(void) {
  MMAddButton(@"Fallout Shelter", @"List save files", ^{
    NSString *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
    NSArray *files = [NSFileManager.defaultManager contentsOfDirectoryAtPath:docs error:nil];
    NSPredicate *sav = [NSPredicate predicateWithFormat:@"self ENDSWITH[c] '.sav'"];
    NSArray *saves = [files filteredArrayUsingPredicate:sav];
    MMToast(saves.count ? [saves componentsJoinedByString:@", "] : @"No .sav in Documents");
  });
}
