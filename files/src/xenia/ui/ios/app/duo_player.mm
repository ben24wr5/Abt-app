// ABT: a one-game start screen, colours and settings on top of XeniOS.
// Released under the BSD license, like XeniOS - see LICENSE in the root.
// Compiled without ARC, like the rest of the app.

#import "xenia/ui/ios/app/duo_player.h"

#import <PhotosUI/PhotosUI.h>

#include <algorithm>
#include <cmath>
#include <string>

#import "xenia/ui/ios/app/ios_main_view_controller_private.h"
#include "xenia/ui/ios/touch/touch_layout_library_ios.h"

NSNotificationName const DuoLookDidChangeNotification = @"DuoLookDidChangeNotification";

static NSString* const kDuoLookKey = @"DuoLook";
static NSString* const kDuoOwnColourKey = @"DuoOwnColour";
static NSString* const kDuoIconPositionKey = @"DuoIconPosition";

namespace {

struct DuoPreset {
  NSString* name;
  uint32_t panel;
  uint32_t highlight;
};

const DuoPreset kDuoPresets[] = {
    {@"Midnight", 0x1a2130, 0x7fe0c3}, {@"Ocean", 0x0b3a5c, 0x6fd0ff},
    {@"Forest", 0x17382b, 0xa6e887},   {@"Sunset", 0x4a1f2e, 0xffa679},
    {@"Violet", 0x2e2150, 0xc9adff},   {@"Black", 0x000000, 0xffffff},
    {@"Light", 0xe9edf3, 0x0b6b57},
};
constexpr NSInteger kDuoPresetCount = sizeof(kDuoPresets) / sizeof(kDuoPresets[0]);

UIColor* DuoColour(uint32_t rgb) {
  return [UIColor colorWithRed:((rgb >> 16) & 0xff) / 255.0
                         green:((rgb >> 8) & 0xff) / 255.0
                          blue:(rgb & 0xff) / 255.0
                         alpha:1.0];
}

CGFloat DuoLuminance(UIColor* colour) {
  CGFloat c[3] = {0, 0, 0}, alpha = 1;
  [colour getRed:&c[0] green:&c[1] blue:&c[2] alpha:&alpha];
  for (CGFloat& v : c) {
    v = std::clamp<CGFloat>(v, 0.0, 1.0);
    v = v <= 0.04045 ? v / 12.92 : std::pow((v + 0.055) / 1.055, 2.4);
  }
  return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2];
}

NSURL* DuoIconURL() {
  NSURL* folder = [[NSFileManager defaultManager] URLForDirectory:NSApplicationSupportDirectory
                                                         inDomain:NSUserDomainMask
                                                appropriateForURL:nil
                                                           create:YES
                                                            error:nil];
  return [folder URLByAppendingPathComponent:@"duo_icon.jpg"];
}

void DuoLookChanged() {
  [[NSNotificationCenter defaultCenter] postNotificationName:DuoLookDidChangeNotification
                                                      object:nil];
}

UIImage* DuoDrawImage(CGSize size, void (^draw)(void)) {
  UIGraphicsImageRendererFormat* format = [UIGraphicsImageRendererFormat preferredFormat];
  format.scale = 2.0;
  UIGraphicsImageRenderer* renderer =
      [[[UIGraphicsImageRenderer alloc] initWithSize:size format:format] autorelease];
  return [renderer imageWithActions:^(UIGraphicsImageRendererContext* __unused context) {
    draw();
  }];
}

// The plain disc shown until the user picks a photo.
UIImage* DuoPlainIcon() {
  return DuoDrawImage(CGSizeMake(280, 280), ^{
    [DuoColour(0x3d6fd6) setFill];
    UIRectFill(CGRectMake(0, 0, 280, 280));
    [[UIColor whiteColor] set];
    UIBezierPath* ring = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(56, 56, 168, 168)];
    ring.lineWidth = 17;
    [ring stroke];
    [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(120, 120, 40, 40)] fill];
  });
}

UIImage* DuoSwatch(UIColor* panel, UIColor* highlight) {
  return DuoDrawImage(CGSizeMake(30, 30), ^{
    [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(1, 1, 28, 28)] addClip];
    [panel setFill];
    UIRectFill(CGRectMake(0, 0, 15, 30));
    [highlight setFill];
    UIRectFill(CGRectMake(15, 0, 15, 30));
  });
}

struct DuoLayoutChoice {
  const char* local_id;
  NSString* title;
  NSString* detail;
};
const DuoLayoutChoice kDuoLayouts[] = {
    {xe::ui::kOfficialTouchLayoutDuoXboxOneLocalID, @"Xbox One", @"View and Menu buttons"},
    {xe::ui::kOfficialTouchLayoutDuoXbox360LocalID, @"Xbox 360", @"Back and Start buttons"},
    {xe::ui::kOfficialTouchLayoutDuoPS5LocalID, @"PS5", @"Touch pad, shapes, L1 to R2"},
};
constexpr NSInteger kDuoLayoutCount = sizeof(kDuoLayouts) / sizeof(kDuoLayouts[0]);

}  // namespace

@implementation DuoLook

+ (NSArray<NSString*>*)names {
  NSMutableArray<NSString*>* names = [NSMutableArray array];
  for (const DuoPreset& preset : kDuoPresets) {
    [names addObject:preset.name];
  }
  return names;
}

+ (UIColor*)ownColour {
  NSArray* parts = [[NSUserDefaults standardUserDefaults] arrayForKey:kDuoOwnColourKey];
  if (parts.count != 3) {
    return nil;
  }
  for (id part in parts) {
    if (![part isKindOfClass:[NSNumber class]]) {
      return nil;
    }
  }
  return [UIColor colorWithRed:[parts[0] doubleValue]
                         green:[parts[1] doubleValue]
                          blue:[parts[2] doubleValue]
                         alpha:1.0];
}

+ (NSInteger)selectedIndex {
  const NSInteger index = [[NSUserDefaults standardUserDefaults] integerForKey:kDuoLookKey];
  if (index == -1 && [self ownColour]) {
    return NSNotFound;
  }
  return index >= 0 && index < kDuoPresetCount ? index : 0;
}

+ (void)selectIndex:(NSInteger)index {
  if (index < 0 || index >= kDuoPresetCount) {
    return;
  }
  [[NSUserDefaults standardUserDefaults] setInteger:index forKey:kDuoLookKey];
  DuoLookChanged();
}

+ (void)selectOwnColour:(UIColor*)colour {
  CGFloat r = 0, g = 0, b = 0, a = 1;
  if (![colour getRed:&r green:&g blue:&b alpha:&a]) {
    return;
  }
  // Colours picked on a wide-gamut screen can lie outside 0 to 1.
  NSArray* parts = @[
    @(std::clamp<CGFloat>(r, 0, 1)), @(std::clamp<CGFloat>(g, 0, 1)),
    @(std::clamp<CGFloat>(b, 0, 1))
  ];
  [[NSUserDefaults standardUserDefaults] setObject:parts forKey:kDuoOwnColourKey];
  [[NSUserDefaults standardUserDefaults] setInteger:-1 forKey:kDuoLookKey];
  DuoLookChanged();
}

+ (UIColor*)panelAtIndex:(NSInteger)index {
  return DuoColour(kDuoPresets[index].panel);
}

+ (UIColor*)highlightAtIndex:(NSInteger)index {
  return DuoColour(kDuoPresets[index].highlight);
}

+ (UIColor*)panel {
  const NSInteger index = [self selectedIndex];
  return index == NSNotFound ? [self ownColour] : [self panelAtIndex:index];
}

+ (UIColor*)highlight {
  const NSInteger index = [self selectedIndex];
  if (index != NSNotFound) {
    return [self highlightAtIndex:index];
  }
  return DuoLuminance([self panel]) > 0.18 ? DuoColour(0x1a2130) : [UIColor whiteColor];
}

+ (UIColor*)ink {
  return DuoLuminance([self panel]) > 0.18 ? DuoColour(0x10141d) : [UIColor whiteColor];
}

+ (UIColor*)highlightInk {
  return DuoLuminance([self highlight]) > 0.18 ? DuoColour(0x0b1a16) : [UIColor whiteColor];
}

+ (UIColor*)deck {
  UIColor* panel = [self panel];
  const CGFloat luminance = DuoLuminance(panel);
  if (luminance <= 0.06) {
    return panel;
  }
  CGFloat r = 0, g = 0, b = 0, a = 1;
  [panel getRed:&r green:&g blue:&b alpha:&a];
  const CGFloat keep = std::sqrt(0.045 / luminance);
  return [UIColor colorWithRed:r * keep green:g * keep blue:b * keep alpha:1.0];
}

+ (CGFloat)iconPosition {
  NSNumber* value = [[NSUserDefaults standardUserDefaults] objectForKey:kDuoIconPositionKey];
  return [value isKindOfClass:[NSNumber class]] ? std::clamp(value.doubleValue, 0.0, 1.0) : 0.5;
}

+ (void)setIconPosition:(CGFloat)position {
  [[NSUserDefaults standardUserDefaults] setDouble:std::clamp<CGFloat>(position, 0, 1)
                                            forKey:kDuoIconPositionKey];
  DuoLookChanged();
}

+ (UIImage*)iconPhoto {
  UIImage* photo = [UIImage imageWithContentsOfFile:DuoIconURL().path];
  if (!photo || photo.size.width <= 0 || photo.size.height <= 0) {
    return nil;
  }
  const CGFloat side = 280;
  const CGFloat scale = side / MIN(photo.size.width, photo.size.height);
  const CGSize size = CGSizeMake(photo.size.width * scale, photo.size.height * scale);
  const CGFloat position = [self iconPosition];
  return DuoDrawImage(CGSizeMake(side, side), ^{
    [photo drawInRect:CGRectMake((side - size.width) * position, (side - size.height) * position,
                                 size.width, size.height)];
  });
}

+ (BOOL)setIconPhoto:(UIImage*)photo {
  BOOL saved = YES;
  if (photo) {
    const CGFloat shorter = MIN(photo.size.width, photo.size.height);
    if (shorter <= 0) {
      return NO;
    }
    const CGFloat scale = MIN(1.0, 600.0 / shorter);
    const CGSize size = CGSizeMake(photo.size.width * scale, photo.size.height * scale);
    // Drawn again: smaller, upright and without the photo's location.
    UIImage* small = DuoDrawImage(size, ^{
      [[UIColor whiteColor] setFill];
      UIRectFill(CGRectMake(0, 0, size.width, size.height));
      [photo drawInRect:CGRectMake(0, 0, size.width, size.height)];
    });
    saved = [UIImageJPEGRepresentation(small, 0.9) writeToURL:DuoIconURL() atomically:YES];
  } else {
    [[NSFileManager defaultManager] removeItemAtURL:DuoIconURL() error:nil];
  }
  [[NSUserDefaults standardUserDefaults] removeObjectForKey:kDuoIconPositionKey];
  DuoLookChanged();
  return saved;
}

@end

#pragma mark - Settings

typedef NS_ENUM(NSInteger, DuoSection) {
  DuoSectionIcon = 0,
  DuoSectionLayout,
  DuoSectionColours,
  DuoSectionGame,
  DuoSectionCount,
};

@interface DuoSettingsViewController
    : UITableViewController <PHPickerViewControllerDelegate, UIColorPickerViewControllerDelegate>
- (instancetype)initWithHost:(XeniaViewController*)host;
@end

@implementation DuoSettingsViewController {
  XeniaViewController* host_;  // not retained: it outlives every sheet it presents
}

- (instancetype)initWithHost:(XeniaViewController*)host {
  self = [super initWithStyle:UITableViewStyleInsetGrouped];
  if (self) {
    host_ = host;
    self.title = @"Settings";
  }
  return self;
}

- (void)viewDidLoad {
  [super viewDidLoad];
  self.navigationItem.rightBarButtonItem =
      [[[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone
                                                     target:self
                                                     action:@selector(done)] autorelease];
  [self applyLook];
}

- (void)applyLook {
  self.view.tintColor = [DuoLook highlight];
  self.navigationController.navigationBar.tintColor = [DuoLook highlight];
  self.overrideUserInterfaceStyle = DuoLuminance([DuoLook panel]) > 0.18
                                        ? UIUserInterfaceStyleLight
                                        : UIUserInterfaceStyleDark;
  self.navigationController.overrideUserInterfaceStyle = self.overrideUserInterfaceStyle;
  self.tableView.backgroundColor = [DuoLook panel];
}

- (void)done {
  [self dismissViewControllerAnimated:YES completion:nil];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView*)__unused tableView {
  return DuoSectionCount;
}

- (NSInteger)tableView:(UITableView*)__unused tableView numberOfRowsInSection:(NSInteger)section {
  switch (section) {
    case DuoSectionIcon:
      return [DuoLook iconPhoto] ? 3 : 1;
    case DuoSectionLayout:
      return kDuoLayoutCount;
    case DuoSectionColours:
      return kDuoPresetCount + 1;
    default:
      return 4;
  }
}

- (NSString*)tableView:(UITableView*)__unused tableView
    titleForHeaderInSection:(NSInteger)section {
  switch (section) {
    case DuoSectionIcon:
      return @"Game icon";
    case DuoSectionLayout:
      return @"Controller layout";
    case DuoSectionColours:
      return @"Colours";
    default:
      return @"Game";
  }
}

- (NSString*)tableView:(UITableView*)__unused tableView
    titleForFooterInSection:(NSInteger)section {
  if (section == DuoSectionIcon) {
    return @"Your photo stays on this phone.";
  }
  if (section == DuoSectionGame) {
    return @"Runs on XeniOS, based on Xenia. Licences are in Emulator settings, under About.";
  }
  return nil;
}

- (UITableViewCell*)tableView:(UITableView*)__unused tableView
        cellForRowAtIndexPath:(NSIndexPath*)path {
  UITableViewCell* cell =
      [[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle
                              reuseIdentifier:nil] autorelease];
  cell.detailTextLabel.textColor = [UIColor secondaryLabelColor];
  BOOL chosen = NO;
  if (path.section == DuoSectionIcon) {
    if (path.row == 0) {
      cell.textLabel.text = @"Choose icon photo";
      cell.imageView.image = [UIImage systemImageNamed:@"photo"];
    } else if (path.row == 1) {
      cell.textLabel.text = @"Position";
      cell.selectionStyle = UITableViewCellSelectionStyleNone;
      UISlider* slider = [[[UISlider alloc] initWithFrame:CGRectMake(0, 0, 200, 44)] autorelease];
      slider.value = static_cast<float>([DuoLook iconPosition]);
      slider.continuous = NO;
      slider.accessibilityLabel = @"Photo position";
      [slider addTarget:self
                    action:@selector(positionChanged:)
          forControlEvents:UIControlEventValueChanged];
      cell.accessoryView = slider;
    } else {
      cell.textLabel.text = @"Plain icon";
      cell.imageView.image = [UIImage systemImageNamed:@"opticaldisc"];
    }
  } else if (path.section == DuoSectionLayout) {
    const DuoLayoutChoice& choice = kDuoLayouts[path.row];
    cell.textLabel.text = choice.title;
    cell.detailTextLabel.text = choice.detail;
    std::string current = xe::ui::ReadGlobalTouchLayoutAssignment();
    if (current.empty()) {
      current = xe::ui::DefaultOfficialTouchLayoutLocalID();
    }
    chosen = current == choice.local_id;
  } else if (path.section == DuoSectionColours) {
    const NSInteger selected = [DuoLook selectedIndex];
    if (path.row < kDuoPresetCount) {
      cell.textLabel.text = [DuoLook names][path.row];
      cell.imageView.image =
          DuoSwatch([DuoLook panelAtIndex:path.row], [DuoLook highlightAtIndex:path.row]);
      chosen = selected == path.row;
    } else {
      cell.textLabel.text = @"Your own";
      cell.imageView.image = [UIImage systemImageNamed:@"paintpalette"];
      chosen = selected == NSNotFound;
    }
  } else {
    NSArray<NSString*>* titles = @[ @"Choose ISO again", @"Use the ISO's folder", @"Turn on JIT", @"Emulator settings" ];
    NSArray<NSString*>* images = @[ @"opticaldisc", @"folder", @"bolt", @"gearshape" ];
    cell.textLabel.text = titles[path.row];
    cell.imageView.image = [UIImage systemImageNamed:images[path.row]];
  }
  if (chosen) {
    cell.accessoryType = UITableViewCellAccessoryCheckmark;
    cell.accessibilityTraits |= UIAccessibilityTraitSelected;
  }
  return cell;
}

- (void)tableView:(UITableView*)tableView didSelectRowAtIndexPath:(NSIndexPath*)path {
  [tableView deselectRowAtIndexPath:path animated:YES];
  if (path.section == DuoSectionIcon) {
    if (path.row == 0) {
      PHPickerConfiguration* configuration = [[[PHPickerConfiguration alloc] init] autorelease];
      configuration.filter = [PHPickerFilter imagesFilter];
      configuration.selectionLimit = 1;
      PHPickerViewController* picker =
          [[[PHPickerViewController alloc] initWithConfiguration:configuration] autorelease];
      picker.delegate = self;
      [self presentViewController:picker animated:YES completion:nil];
    } else if (path.row == 2) {
      [DuoLook setIconPhoto:nil];
      [tableView reloadData];
    }
  } else if (path.section == DuoSectionLayout) {
    xe::ui::WriteGlobalTouchLayoutAssignment(kDuoLayouts[path.row].local_id);
    [tableView reloadData];
  } else if (path.section == DuoSectionColours) {
    if (path.row < kDuoPresetCount) {
      [DuoLook selectIndex:path.row];
      [self applyLook];
      [tableView reloadData];
    } else {
      UIColorPickerViewController* picker =
          [[[UIColorPickerViewController alloc] init] autorelease];
      picker.supportsAlpha = NO;
      picker.selectedColor = [DuoLook panel];
      picker.delegate = self;
      [self presentViewController:picker animated:YES completion:nil];
    }
  } else {
    XeniaViewController* host = host_;
    const NSInteger row = path.row;
    [self dismissViewControllerAnimated:YES
                             completion:^{
                               if (row == 0) {
                                 [host.documentImportCoordinator presentGameCopyPicker];
                               } else if (row == 1) {
                                 [host.documentImportCoordinator
                                     presentExternalLibraryFolderPicker];
                               } else if (row == 2) {
                                 [host turnOnJITTapped];
                               } else {
                                 [host openSettingsTapped:nil];
                               }
                             }];
  }
}

- (void)positionChanged:(UISlider*)slider {
  [DuoLook setIconPosition:slider.value];
}

- (void)picker:(PHPickerViewController*)picker didFinishPicking:(NSArray<PHPickerResult*>*)results {
  [picker dismissViewControllerAnimated:YES completion:nil];
  NSItemProvider* provider = results.firstObject.itemProvider;
  if (!provider) {
    return;
  }
  if (![provider canLoadObjectOfClass:[UIImage class]]) {
    [self photoFailed];
    return;
  }
  // The block keeps self until the photo has loaded, then lets go on the main thread.
  [provider loadObjectOfClass:[UIImage class]
            completionHandler:^(id<NSItemProviderReading> object, NSError* __unused error) {
              UIImage* photo =
                  [(id)object isKindOfClass:[UIImage class]] ? (UIImage*)object : nil;
              dispatch_async(dispatch_get_main_queue(), ^{
                if (photo && [DuoLook setIconPhoto:photo]) {
                  [self.tableView reloadData];
                } else {
                  [self photoFailed];
                }
              });
            }];
}

- (void)photoFailed {
  UIAlertController* alert =
      [UIAlertController alertControllerWithTitle:@"Could not use that photo"
                                          message:@"Try another one."
                                   preferredStyle:UIAlertControllerStyleAlert];
  [alert addAction:[UIAlertAction actionWithTitle:@"OK"
                                            style:UIAlertActionStyleDefault
                                          handler:nil]];
  UIViewController* presenter = self;
  if (self.presentedViewController && !self.presentedViewController.isBeingDismissed) {
    presenter = self.presentedViewController;
  }
  [presenter presentViewController:alert animated:YES completion:nil];
}

- (void)colorPickerViewController:(UIColorPickerViewController*)__unused picker
                   didSelectColor:(UIColor*)colour
                     continuously:(BOOL)__unused continuously {
  [DuoLook selectOwnColour:colour];
  [self applyLook];
  [self.tableView reloadData];
}

@end

#pragma mark - Start screen

// Rounds its own corners, once it has its size.
@interface DuoIconButton : UIButton
@end

@implementation DuoIconButton
- (void)layoutSubviews {
  [super layoutSubviews];
  self.layer.cornerRadius = self.bounds.size.width * 0.225;
}
@end

@implementation DuoStartView {
  XeniaViewController* host_;  // not retained: this view is in its view
  DuoGameState state_;
  BOOL jit_on_;
  UILabel* title_;
  UIButton* icon_;
  UILabel* status_;
  UIButton* choose_;
  UIButton* folder_;
  UILabel* message_;
  UIButton* jit_;
  UIButton* settings_;
}

- (instancetype)initWithHost:(XeniaViewController*)host {
  self = [super initWithFrame:CGRectZero];
  if (!self) {
    return nil;
  }
  host_ = host;
  self.accessibilityViewIsModal = YES;

  title_ = [[UILabel alloc] init];
  title_.font = [UIFont systemFontOfSize:24 weight:UIFontWeightBold];
  title_.textAlignment = NSTextAlignmentCenter;
  title_.numberOfLines = 0;
  title_.text = @"Your game";

  icon_ = [[DuoIconButton buttonWithType:UIButtonTypeCustom] retain];
  icon_.accessibilityLabel = @"Play";
  icon_.clipsToBounds = YES;
  icon_.layer.cornerCurve = kCACornerCurveContinuous;
  icon_.layer.borderWidth = 4;
  icon_.imageView.contentMode = UIViewContentModeScaleAspectFill;
  icon_.contentHorizontalAlignment = UIControlContentHorizontalAlignmentFill;
  icon_.contentVerticalAlignment = UIControlContentVerticalAlignmentFill;
  [icon_ addTarget:self action:@selector(play) forControlEvents:UIControlEventTouchUpInside];

  status_ = [[UILabel alloc] init];
  status_.font = [UIFont systemFontOfSize:17];
  status_.textAlignment = NSTextAlignmentCenter;
  status_.numberOfLines = 0;

  choose_ = [[self buttonWithTitle:@"Choose ISO" action:@selector(chooseISO)] retain];
  folder_ = [[self buttonWithTitle:@"Check ABT's folder" action:@selector(checkFolder)] retain];
  message_ = [[UILabel alloc] init];
  message_.font = [UIFont systemFontOfSize:15];
  message_.textAlignment = NSTextAlignmentCenter;
  message_.numberOfLines = 0;
  message_.hidden = YES;
  jit_ = [[self buttonWithTitle:@"Turn on JIT" action:@selector(turnOnJIT)] retain];
  settings_ = [[self buttonWithTitle:@"Settings" action:@selector(openSettings)] retain];

  UIStackView* stack = [[[UIStackView alloc]
      initWithArrangedSubviews:@[ title_, icon_, status_, choose_, folder_, jit_, settings_, message_ ]] autorelease];
  stack.axis = UILayoutConstraintAxisVertical;
  stack.alignment = UIStackViewAlignmentCenter;
  stack.spacing = 14;
  stack.translatesAutoresizingMaskIntoConstraints = NO;
  [self addSubview:stack];

  UILayoutGuide* safe = self.safeAreaLayoutGuide;
  // As large as fits: 280 points, or less on a short screen.
  NSLayoutConstraint* large = [icon_.widthAnchor constraintEqualToConstant:280];
  large.priority = UILayoutPriorityDefaultHigh;
  [NSLayoutConstraint activateConstraints:@[
    [stack.centerXAnchor constraintEqualToAnchor:safe.centerXAnchor],
    [stack.centerYAnchor constraintEqualToAnchor:safe.centerYAnchor],
    [stack.leadingAnchor constraintGreaterThanOrEqualToAnchor:safe.leadingAnchor constant:20],
    [stack.topAnchor constraintGreaterThanOrEqualToAnchor:safe.topAnchor constant:8],
    [icon_.heightAnchor constraintEqualToAnchor:icon_.widthAnchor],
    [icon_.widthAnchor constraintLessThanOrEqualToAnchor:safe.heightAnchor multiplier:0.38],
    large,
  ]];

  [[NSNotificationCenter defaultCenter] addObserver:self
                                           selector:@selector(applyLook)
                                               name:DuoLookDidChangeNotification
                                             object:nil];
  [self applyLook];
  [self refresh];
  return self;
}

- (void)dealloc {
  [[NSNotificationCenter defaultCenter] removeObserver:self];
  [title_ release];
  [icon_ release];
  [status_ release];
  [choose_ release];
  [folder_ release];
  [message_ release];
  [jit_ release];
  [settings_ release];
  [super dealloc];
}

- (UIButton*)buttonWithTitle:(NSString*)title action:(SEL)action {
  UIButtonConfiguration* configuration = [UIButtonConfiguration filledButtonConfiguration];
  configuration.title = title;
  configuration.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
  configuration.contentInsets = NSDirectionalEdgeInsetsMake(12, 24, 12, 24);
  UIButton* button = [UIButton buttonWithConfiguration:configuration primaryAction:nil];
  [button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
  return button;
}

- (void)paintButton:(UIButton*)button strong:(BOOL)strong {
  UIButtonConfiguration* configuration = [[button.configuration copy] autorelease];
  configuration.baseBackgroundColor =
      strong ? [DuoLook highlight] : [[DuoLook ink] colorWithAlphaComponent:0.14];
  configuration.baseForegroundColor = strong ? [DuoLook highlightInk] : [DuoLook ink];
  button.configuration = configuration;
}

- (void)applyLook {
  self.backgroundColor = [DuoLook panel];
  title_.textColor = [DuoLook ink];
  status_.textColor = [[DuoLook ink] colorWithAlphaComponent:0.8];
  icon_.layer.borderColor = [DuoLook highlight].CGColor;
  [icon_ setImage:[DuoLook iconPhoto] ?: DuoPlainIcon() forState:UIControlStateNormal];
  [self paintButton:choose_ strong:YES];
  [self paintButton:folder_ strong:NO];
  [self paintButton:jit_ strong:YES];
  message_.textColor = [DuoLook ink];
  [self paintButton:settings_ strong:NO];
}

- (void)refresh {
  // Any game that was added can be tried: a release from another region can have another id.
  const BOOL ready = state_ != DuoGameStateNone;
  icon_.enabled = ready;
  icon_.alpha = ready ? 1.0 : 0.5;
  choose_.hidden = state_ == DuoGameStateReady;
  folder_.hidden = ready;
  jit_.hidden = !ready || jit_on_;
  switch (state_) {
    case DuoGameStateNone:
      status_.text = @"Tap Choose ISO and pick your game. Or, in the Files app, move the ISO into "
                     @"On My iPhone > ABT, then tap Check ABT's folder.";
      break;
    case DuoGameStateOtherGame:
      status_.text = @"This may be a different game or version. You can still tap the icon to try it.";
      break;
    case DuoGameStateReady:
      status_.text = jit_on_ ? @"Tap the icon to play" : @"Turn on JIT, then tap the icon to play";
      break;
  }
}

- (void)setGameState:(DuoGameState)state title:(NSString*)title {
  state_ = state;
  title_.text = title.length ? title : @"Your game";
  [self refresh];
}

- (void)showMessage:(NSString*)message {
  message_.text = message;
  message_.hidden = message.length == 0;
}

- (void)setJITOn:(BOOL)on {
  jit_on_ = on;
  [self refresh];
}

- (void)play {
  [host_ duoPlay];
}

- (void)chooseISO {
  // As a copy: in an app signed by a sideloading tool, Open does nothing in the other picker.
  [host_.documentImportCoordinator presentGameCopyPicker];
}

- (void)checkFolder {
  [host_ duoCheckFolder];
}

- (void)turnOnJIT {
  [host_ turnOnJITTapped];
}

- (void)openSettings {
  DuoSettingsViewController* settings =
      [[[DuoSettingsViewController alloc] initWithHost:host_] autorelease];
  UINavigationController* navigation =
      [[[UINavigationController alloc] initWithRootViewController:settings] autorelease];
  [[host_ topPresenter] presentViewController:navigation animated:YES completion:nil];
}

@end
