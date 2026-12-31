// ABT: a one-game start screen, colours and settings on top of XeniOS.
// Released under the BSD license, like XeniOS - see LICENSE in the root.
#ifndef XENIA_UI_IOS_APP_DUO_PLAYER_H_
#define XENIA_UI_IOS_APP_DUO_PLAYER_H_

#import <UIKit/UIKit.h>

#include <cstdint>

@class XeniaViewController;

// The one game this app is for (the disc's own title id).
static constexpr uint32_t kDuoGameTitleId = 0x415608E4;

typedef NS_ENUM(NSInteger, DuoGameState) {
  DuoGameStateNone = 0,   // no game added yet
  DuoGameStateOtherGame,  // a game was added, but its id is not the expected one
  DuoGameStateReady,
};

// Posted when the colours or the icon photo change.
extern NSNotificationName const DuoLookDidChangeNotification;

@interface DuoLook : NSObject
+ (NSArray<NSString*>*)names;
+ (NSInteger)selectedIndex;  // NSNotFound: the user's own colour
+ (void)selectIndex:(NSInteger)index;
+ (void)selectOwnColour:(UIColor*)colour;
+ (UIColor*)panelAtIndex:(NSInteger)index;
+ (UIColor*)highlightAtIndex:(NSInteger)index;
+ (UIColor*)panel;
+ (UIColor*)highlight;
+ (UIColor*)ink;          // text on the panel
+ (UIColor*)highlightInk;  // text on the highlight
// Behind the touch controls in a game: the panel, kept dark enough for the light buttons.
+ (UIColor*)deck;
+ (UIImage*)iconPhoto;  // the user's own picture, cropped square, or nil
+ (BOOL)setIconPhoto:(UIImage*)photo;
+ (CGFloat)iconPosition;  // 0 top or left, 1 bottom or right
+ (void)setIconPosition:(CGFloat)position;
@end

@interface DuoStartView : UIView
- (instancetype)initWithHost:(XeniaViewController*)host;
// |title|: the game's own title, read from the user's disc image; nil until it is added.
- (void)setGameState:(DuoGameState)state title:(NSString*)title;
- (void)setJITOn:(BOOL)on;
// What the app has to say (an import that failed, say), shown here as this covers the library.
- (void)showMessage:(NSString*)message;
@end

#endif  // XENIA_UI_IOS_APP_DUO_PLAYER_H_
