// Tiny UIKit mod menu: floating draggable button + panel of buttons/toggles/sliders.
#pragma once
#import <UIKit/UIKit.h>

typedef void (^MMAction)(void);
typedef void (^MMBoolAction)(BOOL on);
typedef void (^MMFloatAction)(float value);

#ifdef __cplusplus
extern "C" {
#endif
void MMAddButton(NSString *section, NSString *title, MMAction action);
void MMAddToggle(NSString *section, NSString *title, BOOL on, MMBoolAction action);
void MMAddSlider(NSString *section, NSString *title, float min, float max, float value, MMFloatAction action);
void MMToast(NSString *message);
void MMInstall(void); // create overlay window + floating button (main thread)

// Implemented per game in games/<game>/*.mm (optional; core has a weak no-op).
void MM_RegisterGameMods(void);
#ifdef __cplusplus
}
#endif
