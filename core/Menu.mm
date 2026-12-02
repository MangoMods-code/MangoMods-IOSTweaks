#import "Menu.h"

typedef NS_ENUM(NSInteger, MMKind) { MMKindButton, MMKindToggle, MMKindSlider };

@interface MMItem : NSObject
@property(nonatomic) MMKind kind;
@property(nonatomic, copy) NSString *section, *title;
@property(nonatomic) float min, max, value;
@property(nonatomic) BOOL on;
@property(nonatomic, copy) MMAction action;
@property(nonatomic, copy) MMBoolAction boolAction;
@property(nonatomic, copy) MMFloatAction floatAction;
@end
@implementation MMItem
@end

static NSMutableArray<MMItem *> *gItems;
static UIWindow *gWindow;
static UIView *gPanel;
static UIStackView *gStack;

static NSMutableArray<MMItem *> *Items(void) {
  if (!gItems) gItems = [NSMutableArray new];
  return gItems;
}

// Window that only swallows touches landing on our own controls.
@interface MMPassthroughWindow : UIWindow
@end
@implementation MMPassthroughWindow
- (UIView *)hitTest:(CGPoint)p withEvent:(UIEvent *)e {
  UIView *v = [super hitTest:p withEvent:e];
  return (v == self || v == self.rootViewController.view) ? nil : v;
}
@end

#pragma mark - Registration

void MMAddButton(NSString *section, NSString *title, MMAction action) {
  MMItem *i = [MMItem new];
  i.kind = MMKindButton; i.section = section; i.title = title; i.action = action;
  [Items() addObject:i];
}

void MMAddToggle(NSString *section, NSString *title, BOOL on, MMBoolAction action) {
  MMItem *i = [MMItem new];
  i.kind = MMKindToggle; i.section = section; i.title = title; i.on = on; i.boolAction = action;
  [Items() addObject:i];
}

void MMAddSlider(NSString *section, NSString *title, float min, float max, float value, MMFloatAction action) {
  MMItem *i = [MMItem new];
  i.kind = MMKindSlider; i.section = section; i.title = title;
  i.min = min; i.max = max; i.value = value; i.floatAction = action;
  [Items() addObject:i];
}

#pragma mark - UI

static UILabel *Label(NSString *text, CGFloat size, BOOL bold) {
  UILabel *l = [UILabel new];
  l.text = text;
  l.textColor = UIColor.whiteColor;
  l.font = bold ? [UIFont boldSystemFontOfSize:size] : [UIFont systemFontOfSize:size];
  l.numberOfLines = 0;
  return l;
}

static UIView *RowFor(MMItem *item) {
  switch (item.kind) {
  case MMKindButton: {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    [b setTitle:item.title forState:UIControlStateNormal];
    b.backgroundColor = [UIColor colorWithWhite:1 alpha:0.12];
    b.layer.cornerRadius = 8;
    [b.heightAnchor constraintEqualToConstant:36].active = YES;
    [b addAction:[UIAction actionWithHandler:^(UIAction *a) { if (item.action) item.action(); }]
        forControlEvents:UIControlEventTouchUpInside];
    return b;
  }
  case MMKindToggle: {
    UISwitch *s = [UISwitch new];
    s.on = item.on;
    [s addAction:[UIAction actionWithHandler:^(UIAction *a) {
         item.on = s.on;
         if (item.boolAction) item.boolAction(s.on);
       }]
        forControlEvents:UIControlEventValueChanged];
    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[ Label(item.title, 15, NO), s ]];
    row.alignment = UIStackViewAlignmentCenter;
    return row;
  }
  case MMKindSlider: {
    UILabel *l = Label([NSString stringWithFormat:@"%@: %.1f", item.title, item.value], 15, NO);
    UISlider *s = [UISlider new];
    s.minimumValue = item.min; s.maximumValue = item.max; s.value = item.value;
    s.continuous = NO;
    [s addAction:[UIAction actionWithHandler:^(UIAction *a) {
         item.value = s.value;
         l.text = [NSString stringWithFormat:@"%@: %.1f", item.title, s.value];
         if (item.floatAction) item.floatAction(s.value);
       }]
        forControlEvents:UIControlEventValueChanged];
    UIStackView *col = [[UIStackView alloc] initWithArrangedSubviews:@[ l, s ]];
    col.axis = UILayoutConstraintAxisVertical;
    return col;
  }
  }
  return [UIView new];
}

static void RebuildPanel(void) {
  for (UIView *v in gStack.arrangedSubviews) [v removeFromSuperview];
  [gStack addArrangedSubview:Label(@"Mod Menu", 18, YES)];
  NSString *last = nil;
  for (MMItem *item in Items()) {
    if (![item.section isEqualToString:last]) {
      last = item.section;
      UILabel *h = Label(item.section.uppercaseString, 12, YES);
      h.textColor = [UIColor colorWithWhite:1 alpha:0.6];
      [gStack addArrangedSubview:h];
    }
    [gStack addArrangedSubview:RowFor(item)];
  }
}

static void TogglePanel(void) {
  if (gPanel.hidden) RebuildPanel();
  gPanel.hidden = !gPanel.hidden;
}

void MMToast(NSString *message) {
  dispatch_async(dispatch_get_main_queue(), ^{
    if (!gWindow) return;
    UIView *root = gWindow.rootViewController.view;
    UILabel *t = Label(message, 14, NO);
    t.textAlignment = NSTextAlignmentCenter;
    t.backgroundColor = [UIColor colorWithWhite:0 alpha:0.85];
    t.layer.cornerRadius = 10;
    t.clipsToBounds = YES;
    t.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:t];
    [NSLayoutConstraint activateConstraints:@[
      [t.centerXAnchor constraintEqualToAnchor:root.centerXAnchor],
      [t.bottomAnchor constraintEqualToAnchor:root.safeAreaLayoutGuide.bottomAnchor constant:-40],
      [t.widthAnchor constraintLessThanOrEqualToAnchor:root.widthAnchor constant:-40],
      [t.heightAnchor constraintGreaterThanOrEqualToConstant:40],
    ]];
    [UIView animateWithDuration:0.3 delay:2.5 options:0 animations:^{ t.alpha = 0; }
                     completion:^(BOOL f) { [t removeFromSuperview]; }];
  });
}

void MMInstall(void) {
  if (gWindow) return;
  UIWindowScene *scene = nil;
  for (UIScene *s in UIApplication.sharedApplication.connectedScenes) {
    if (![s isKindOfClass:UIWindowScene.class]) continue;
    scene = (UIWindowScene *)s;
    if (s.activationState == UISceneActivationStateForegroundActive) break;
  }
  gWindow = scene ? [[MMPassthroughWindow alloc] initWithWindowScene:scene]
                  : [[MMPassthroughWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
  gWindow.windowLevel = UIWindowLevelAlert + 1;
  UIViewController *vc = [UIViewController new];
  vc.view.backgroundColor = UIColor.clearColor;
  gWindow.rootViewController = vc;
  gWindow.hidden = NO;
  UIView *root = vc.view;

  // Panel
  gPanel = [UIView new];
  gPanel.backgroundColor = [UIColor colorWithWhite:0.08 alpha:0.92];
  gPanel.layer.cornerRadius = 14;
  gPanel.hidden = YES;
  gPanel.translatesAutoresizingMaskIntoConstraints = NO;
  [root addSubview:gPanel];
  UIScrollView *scroll = [UIScrollView new];
  scroll.translatesAutoresizingMaskIntoConstraints = NO;
  [gPanel addSubview:scroll];
  gStack = [UIStackView new];
  gStack.axis = UILayoutConstraintAxisVertical;
  gStack.spacing = 10;
  gStack.translatesAutoresizingMaskIntoConstraints = NO;
  [scroll addSubview:gStack];
  [NSLayoutConstraint activateConstraints:@[
    [gPanel.centerXAnchor constraintEqualToAnchor:root.centerXAnchor],
    [gPanel.centerYAnchor constraintEqualToAnchor:root.centerYAnchor],
    [gPanel.widthAnchor constraintEqualToConstant:300],
    [gPanel.heightAnchor constraintEqualToAnchor:root.heightAnchor multiplier:0.6],
    [scroll.topAnchor constraintEqualToAnchor:gPanel.topAnchor constant:12],
    [scroll.bottomAnchor constraintEqualToAnchor:gPanel.bottomAnchor constant:-12],
    [scroll.leadingAnchor constraintEqualToAnchor:gPanel.leadingAnchor constant:12],
    [scroll.trailingAnchor constraintEqualToAnchor:gPanel.trailingAnchor constant:-12],
    [gStack.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor],
    [gStack.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor],
    [gStack.leadingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.leadingAnchor],
    [gStack.trailingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.trailingAnchor],
    [gStack.widthAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.widthAnchor],
  ]];

  // Floating draggable button
  UIButton *fab = [UIButton buttonWithType:UIButtonTypeSystem];
  fab.frame = CGRectMake(20, 120, 48, 48);
  fab.layer.cornerRadius = 24;
  fab.backgroundColor = [UIColor colorWithRed:1 green:0.55 blue:0 alpha:0.9];
  [fab setTitle:@"M" forState:UIControlStateNormal];
  [fab setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
  fab.titleLabel.font = [UIFont boldSystemFontOfSize:20];
  [fab addAction:[UIAction actionWithHandler:^(UIAction *a) { TogglePanel(); }]
      forControlEvents:UIControlEventTouchUpInside];
  [root addSubview:fab];

  UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] init];
  [pan addTarget:fab action:@selector(mm_pan:)];
  [fab addGestureRecognizer:pan];
}

@implementation UIButton (MMDrag)
- (void)mm_pan:(UIPanGestureRecognizer *)g {
  CGPoint d = [g translationInView:self.superview];
  self.center = CGPointMake(self.center.x + d.x, self.center.y + d.y);
  [g setTranslation:CGPointZero inView:self.superview];
}
@end

__attribute__((weak)) void MM_RegisterGameMods(void) {}
