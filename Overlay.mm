#import <UIKit/UIKit.h>
#include 
extern "C" {
#include "lua.h"
#include "lualib.h"
#include "lauxlib.h"
}
// Volt / Potassium Dark Theme Palette
#define COL_BG_DARK     [UIColor colorWithRed:16.0/255.0 green:16.0/255.0 blue:20.0/255.0 alpha:0.97]
#define COL_PANEL       [UIColor colorWithRed:23.0/255.0 green:23.0/255.0 blue:29.0/255.0 alpha:1.0]
#define COL_EDITOR_BG   [UIColor colorWithRed:13.0/255.0 green:13.0/255.0 blue:17.0/255.0 alpha:1.0]
#define COL_BORDER      [UIColor colorWithRed:42.0/255.0 green:42.0/255.0 blue:52.0/255.0 alpha:1.0]
#define COL_ACCENT      [UIColor colorWithRed:68.0/255.0 green:138.0/255.0 blue:255.0/255.0 alpha:1.0]
#define COL_TEXT_MAIN   [UIColor colorWithRed:235.0/255.0 green:238.0/255.0 blue:245.0/255.0 alpha:1.0]
#define COL_TEXT_DIM    [UIColor colorWithRed:115.0/255.0 green:120.0/255.0 blue:135.0/255.0 alpha:1.0]
#define COL_GREEN       [UIColor colorWithRed:46.0/255.0 green:204.0/255.0 blue:113.0/255.0 alpha:1.0]
#define COL_RED         [UIColor colorWithRed:235.0/255.0 green:77.0/255.0 blue:75.0/255.0 alpha:1.0]
@interface AlterraExecutor : UIView 
@property (nonatomic, strong) UIButton *toggleButton;
@property (nonatomic, strong) UIView *menuView;
@property (nonatomic, strong) UITextView *lineNumbersView;
@property (nonatomic, strong) UITextView *codeEditor;
@property (nonatomic, strong) UITextView *consoleView;
@property (nonatomic, assign) lua_State *L;
@property (nonatomic, assign) BOOL isMenuOpen;
• (void)logToConsole:(NSString *)msg isError:(BOOL)isError;
@end
static AlterraExecutor *g_alterra = nil;
// Lua print(...) -> prints to Alterra console
static int lua_alterra_print(lua_State *L) {
int n = lua_gettop(L);
NSMutableString *msg = [NSMutableString string];
for (int i = 1; i <= n; i++) {
const char *s = luaL_tolstring(L, i, NULL);
if (i > 1) [msg appendString:@"  "];
if (s) [msg appendString:[NSString stringWithUTF8String:s]];
lua_pop(L, 1);
}
dispatch_async(dispatch_get_main_queue(), ^{
if (g_alterra) {
[g_alterra logToConsole:msg isError:NO];
}
});
return 0;
}
// Lua alert(title, message) -> shows native iOS popup
static int lua_alterra_alert(lua_State *L) {
const char *title = luaL_optstring(L, 1, "Alterra");
const char *body = luaL_optstring(L, 2, "");
NSString *nsTitle = [NSString stringWithUTF8String:title];
NSString *nsBody = [NSString stringWithUTF8String:body];
dispatch_async(dispatch_get_main_queue(), ^{
if (!g_alterra || !g_alterra.window) return;
UIAlertController *ac = [UIAlertController alertControllerWithTitle:nsTitle
message:nsBody
preferredStyle:UIAlertControllerStyleAlert];
[ac addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
UIViewController *root = g_alterra.window.rootViewController;
while (root.presentedViewController) root = root.presentedViewController;
[root presentViewController:ac animated:YES completion:nil];
});
return 0;
}
// Lua setclipboard(text) -> copies text to iOS clipboard
static int lua_alterra_setclipboard(lua_State *L) {
const char *txt = luaL_checkstring(L, 1);
NSString *nsTxt = [NSString stringWithUTF8String:txt];
dispatch_async(dispatch_get_main_queue(), ^{
[UIPasteboard generalPasteboard].string = nsTxt;
});
return 0;
}
@implementation AlterraExecutor
• (instancetype)initWithWindowBounds:(CGRect)bounds {
self = [super initWithFrame:bounds];
if (self) {
g_alterra = self;
self.backgroundColor = [UIColor clearColor];
self.isMenuOpen = NO;// Initialize Lua 5.4 VM
self.L = luaL_newstate();
luaL_openlibs(self.L);
lua_register(self.L, "print", lua_alterra_print);
lua_register(self.L, "alert", lua_alterra_alert);
lua_register(self.L, "setclipboard", lua_alterra_setclipboard);[self setupToggleButton];
[self setupMainMenu];
}
return self;
}
// Pass taps through transparent overlay area to the game underneath
• (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
UIView *hit = [super hitTest:point withEvent:event];
return (hit == self) ? nil : hit;
}
• (void)setupToggleButton {
self.toggleButton = [UIButton buttonWithType:UIButtonTypeCustom];
self.toggleButton.frame = CGRectMake(24, 90, 48, 48);
self.toggleButton.backgroundColor = COL_BG_DARK;
self.toggleButton.layer.cornerRadius = 13.0;
self.toggleButton.layer.cornerCurve = kCACornerCurveContinuous;
self.toggleButton.layer.borderWidth = 1.5;
self.toggleButton.layer.borderColor = COL_ACCENT.CGColor;
self.toggleButton.layer.shadowColor = [UIColor blackColor].CGColor;
self.toggleButton.layer.shadowOpacity = 0.55;
self.toggleButton.layer.shadowOffset = CGSizeMake(0, 4);
self.toggleButton.layer.shadowRadius = 6.0;[self.toggleButton setTitle:@"A" forState:UIControlStateNormal];
[self.toggleButton setTitleColor:COL_TEXT_MAIN forState:UIControlStateNormal];
self.toggleButton.titleLabel.font = [UIFont systemFontOfSize:22.0 weight:UIFontWeightHeavy];[self.toggleButton addTarget:self action:@selector(toggleMenu) forControlEvents:UIControlEventTouchUpInside];UIPanGestureRecognizer *btnPan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handleButtonPan:)];
[self.toggleButton addGestureRecognizer:btnPan];[self addSubview:self.toggleButton];
}
• (void)setupMainMenu {
CGFloat menuW = MIN(360.0, self.bounds.size.width - 32.0);
CGFloat menuH = 265.0;
CGFloat startX = (self.bounds.size.width - menuW) / 2.0;
CGFloat startY = 85.0;self.menuView = [[UIView alloc] initWithFrame:CGRectMake(startX, startY, menuW, menuH)];
self.menuView.backgroundColor = COL_BG_DARK;
self.menuView.layer.cornerRadius = 12.0;
self.menuView.layer.cornerCurve = kCACornerCurveContinuous;
self.menuView.layer.borderWidth = 1.0;
self.menuView.layer.borderColor = COL_BORDER.CGColor;
self.menuView.layer.shadowColor = [UIColor blackColor].CGColor;
self.menuView.layer.shadowOpacity = 0.65;
self.menuView.layer.shadowOffset = CGSizeMake(0, 10);
self.menuView.layer.shadowRadius = 16.0;
self.menuView.hidden = YES;
self.menuView.alpha = 0.0;
[self addSubview:self.menuView];// Header Bar
UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, menuW, 38)];
header.backgroundColor = COL_PANEL;
header.layer.cornerRadius = 12.0;
header.layer.maskedCorners = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner;
[self.menuView addSubview:header];UIView *headerLine = [[UIView alloc] initWithFrame:CGRectMake(0, 37, menuW, 1)];
headerLine.backgroundColor = COL_BORDER;
[header addSubview:headerLine];// Green Status Dot
UIView *statusDot = [[UIView alloc] initWithFrame:CGRectMake(14, 15, 8, 8)];
statusDot.backgroundColor = COL_GREEN;
statusDot.layer.cornerRadius = 4.0;
[header addSubview:statusDot];// Title: Alterra
UILabel *titleLbl = [[UILabel alloc] initWithFrame:CGRectMake(28, 0, 120, 38)];
titleLbl.text = @"Alterra";
titleLbl.font = [UIFont systemFontOfSize:15.0 weight:UIFontWeightBold];
titleLbl.textColor = COL_TEXT_MAIN;
[header addSubview:titleLbl];// Engine Badge
UILabel *tagLbl = [[UILabel alloc] initWithFrame:CGRectMake(menuW - 102, 10, 56, 18)];
tagLbl.text = @"LUA 5.4";
tagLbl.textAlignment = NSTextAlignmentCenter;
tagLbl.font = [UIFont monospacedSystemFontOfSize:9.5 weight:UIFontWeightBold];
tagLbl.textColor = COL_ACCENT;
tagLbl.backgroundColor = [COL_ACCENT colorWithAlphaComponent:0.15];
tagLbl.layer.cornerRadius = 4.0;
tagLbl.clipsToBounds = YES;
[header addSubview:tagLbl];// Minimize Button
UIButton *minBtn = [UIButton buttonWithType:UIButtonTypeSystem];
minBtn.frame = CGRectMake(menuW - 38, 4, 30, 30);
[minBtn setTitle:@"—" forState:UIControlStateNormal];
[minBtn setTitleColor:COL_TEXT_DIM forState:UIControlStateNormal];
minBtn.titleLabel.font = [UIFont systemFontOfSize:14.0 weight:UIFontWeightBold];
[minBtn addTarget:self action:@selector(toggleMenu) forControlEvents:UIControlEventTouchUpInside];
[header addSubview:minBtn];UIPanGestureRecognizer *menuPan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handleMenuPan:)];
[header addGestureRecognizer:menuPan];// Code Editor Box
CGFloat editorTop = 46.0;
CGFloat editorH = 122.0;
UIView *editorBox = [[UIView alloc] initWithFrame:CGRectMake(10, editorTop, menuW - 20, editorH)];
editorBox.backgroundColor = COL_EDITOR_BG;
editorBox.layer.cornerRadius = 7.0;
editorBox.layer.borderWidth = 1.0;
editorBox.layer.borderColor = COL_BORDER.CGColor;
editorBox.clipsToBounds = YES;
[self.menuView addSubview:editorBox];// Line Numbers Gutter
self.lineNumbersView = [[UITextView alloc] initWithFrame:CGRectMake(0, 0, 30, editorH)];
self.lineNumbersView.backgroundColor = [UIColor colorWithRed:18.0/255.0 green:18.0/255.0 blue:23.0/255.0 alpha:1.0];
self.lineNumbersView.font = [UIFont fontWithName:@"Menlo" size:11.5];
self.lineNumbersView.textColor = COL_TEXT_DIM;
self.lineNumbersView.textAlignment = NSTextAlignmentRight;
self.lineNumbersView.editable = NO;
self.lineNumbersView.selectable = NO;
self.lineNumbersView.scrollEnabled = NO;
self.lineNumbersView.textContainerInset = UIEdgeInsetsMake(8, 0, 8, 4);
self.lineNumbersView.text = @"1\n2";
[editorBox addSubview:self.lineNumbersView];// Code Input Box
self.codeEditor = [[UITextView alloc] initWithFrame:CGRectMake(31, 0, editorBox.bounds.size.width - 31, editorH)];
self.codeEditor.backgroundColor = [UIColor clearColor];
self.codeEditor.font = [UIFont fontWithName:@"Menlo" size:11.5];
self.codeEditor.textColor = COL_TEXT_MAIN;
self.codeEditor.tintColor = COL_ACCENT;
self.codeEditor.autocorrectionType = UITextAutocorrectionTypeNo;
self.codeEditor.autocapitalizationType = UITextAutocapitalizationTypeNone;
self.codeEditor.smartQuotesType = UITextSmartQuotesTypeNo;
self.codeEditor.smartDashesType = UITextSmartDashesTypeNo;
self.codeEditor.textContainerInset = UIEdgeInsetsMake(8, 6, 8, 6);
self.codeEditor.delegate = self;
self.codeEditor.text = @"-- Alterra Executor\nprint("Injected & Ready.")";
[editorBox addSubview:self.codeEditor];// Action Buttons
CGFloat btnY = editorTop + editorH + 8.0;
UIButton *execBtn = [self makeActionButton:@"Execute" bg:COL_ACCENT textCol:[UIColor whiteColor] frame:CGRectMake(10, btnY, 92, 28)];
[execBtn addTarget:self action:@selector(executeScript) forControlEvents:UIControlEventTouchUpInside];
[self.menuView addSubview:execBtn];UIButton *clearBtn = [self makeActionButton:@"Clear" bg:COL_PANEL textCol:COL_TEXT_MAIN frame:CGRectMake(108, btnY, 64, 28)];
[clearBtn addTarget:self action:@selector(clearEditor) forControlEvents:UIControlEventTouchUpInside];
[self.menuView addSubview:clearBtn];UIButton *pasteBtn = [self makeActionButton:@"Paste" bg:COL_PANEL textCol:COL_TEXT_MAIN frame:CGRectMake(178, btnY, 64, 28)];
[pasteBtn addTarget:self action:@selector(pasteFromClipboard) forControlEvents:UIControlEventTouchUpInside];
[self.menuView addSubview:pasteBtn];// Output Console
CGFloat consoleY = btnY + 34.0;
self.consoleView = [[UITextView alloc] initWithFrame:CGRectMake(10, consoleY, menuW - 20, menuH - consoleY - 8.0)];
self.consoleView.backgroundColor = COL_EDITOR_BG;
self.consoleView.font = [UIFont fontWithName:@"Menlo" size:10.5];
self.consoleView.textColor = COL_TEXT_DIM;
self.consoleView.editable = NO;
self.consoleView.layer.cornerRadius = 6.0;
self.consoleView.layer.borderWidth = 1.0;
self.consoleView.layer.borderColor = COL_BORDER.CGColor;
self.consoleView.textContainerInset = UIEdgeInsetsMake(5, 6, 5, 6);
self.consoleView.text = @"[Alterra] Attached to process.";
[self.menuView addSubview:self.consoleView];
}
• (UIButton *)makeActionButton:(NSString *)title bg:(UIColor *)bg textCol:(UIColor *)tc frame:(CGRect)frame {
UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
btn.frame = frame;
btn.backgroundColor = bg;
btn.layer.cornerRadius = 6.0;
btn.layer.borderWidth = 1.0;
btn.layer.borderColor = (bg == COL_ACCENT) ? COL_ACCENT.CGColor : COL_BORDER.CGColor;
[btn setTitle:title forState:UIControlStateNormal];
[btn setTitleColor:tc forState:UIControlStateNormal];
btn.titleLabel.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightSemibold];
return btn;
}
#pragma mark - Editor Line Sync
• (void)textViewDidChange:(UITextView *)textView {
[self updateLineNumbers];
}
• (void)scrollViewDidScroll:(UIScrollView *)scrollView {
if (scrollView == self.codeEditor) {
self.lineNumbersView.contentOffset = self.codeEditor.contentOffset;
}
}
• (void)updateLineNumbers {
NSArray *lines = [self.codeEditor.text componentsSeparatedByString:@"\n"];
NSMutableString *numStr = [NSMutableString string];
for (NSUInteger i = 1; i <= lines.count; i++) {
[numStr appendFormat:@"%lu\n", (unsigned long)i];
}
self.lineNumbersView.text = numStr;
}
#pragma mark - Execution & Controls
• (void)executeScript {
[self.codeEditor resignFirstResponder];
NSString *script = self.codeEditor.text;
if (script.length == 0 || !self.L) return;int status = luaL_dostring(self.L, [script UTF8String]);
if (status != LUA_OK) {
const char *err = lua_tostring(self.L, -1);
NSString *errMsg = [NSString stringWithFormat:@"Error: %s", err ? err : "Unknown syntax error"];
[self logToConsole:errMsg isError:YES];
lua_pop(self.L, 1);
} else {
[self logToConsole:@"(Ran!)" isError:NO];
}
}
• (void)clearEditor {
self.codeEditor.text = @"";
[self updateLineNumbers];
}
• (void)pasteFromClipboard {
NSString *clip = [UIPasteboard generalPasteboard].string;
if (clip && clip.length > 0) {
self.codeEditor.text = clip;
[self updateLineNumbers];
[self logToConsole:@"Pasted script from clipboard." isError:NO];
}
}
• (void)logToConsole:(NSString *)msg isError:(BOOL)isError {
self.consoleView.textColor = isError ? COL_RED : COL_GREEN;
self.consoleView.text = [NSString stringWithFormat:@"[Alterra] %@", msg];
}
#pragma mark - Toggle & Dragging
• (void)toggleMenu {
[self.codeEditor resignFirstResponder];
self.isMenuOpen = !self.isMenuOpen;if (self.isMenuOpen) {
self.menuView.hidden = NO;
self.menuView.transform = CGAffineTransformMakeScale(0.94, 0.94);
[UIView animateWithDuration:0.18 delay:0 options:UIViewAnimationOptionCurveEaseOut animations:^{
self.menuView.alpha = 1.0;
self.menuView.transform = CGAffineTransformIdentity;
self.toggleButton.layer.borderColor = COL_GREEN.CGColor;
} completion:nil];
} else {
[UIView animateWithDuration:0.15 delay:0 options:UIViewAnimationOptionCurveEaseIn animations:^{
self.menuView.alpha = 0.0;
self.menuView.transform = CGAffineTransformMakeScale(0.94, 0.94);
self.toggleButton.layer.borderColor = COL_ACCENT.CGColor;
} completion:^(BOOL finished) {
self.menuView.hidden = YES;
}];
}
}
• (void)handleButtonPan:(UIPanGestureRecognizer *)gesture {
CGPoint translation = [gesture translationInView:self];self.toggleButton.center = CGPointMake(self.toggleButton.center.x + translation.x,
self.toggleButton.center.y + translation.y);
[gesture setTranslation:CGPointZero inView:self];
}
• (void)handleMenuPan:(UIPanGestureRecognizer *)gesture {
CGPoint translation = [gesture translationInView:self];self.menuView.center = CGPointMake(self.menuView.center.x + translation.x,
self.menuView.center.y + translation.y);
[gesture setTranslation:CGPointZero inView:self];
}
@end
static UIWindow* GetActiveWindow() {
for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
if (scene.activationState == UISceneActivationStateForegroundActive &&
[scene isKindOfClass:[UIWindowScene class]]) {
UIWindowScene *windowScene = (UIWindowScene *)scene;
for (UIWindow *window in windowScene.windows) {
if (window.isKeyWindow) {
return window;
}
}
}
}
return nil;
}
attribute((constructor))
static void InitializeAlterra() {
dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
UIWindow *mainWindow = GetActiveWindow();
if (mainWindow) {
AlterraExecutor *overlay = [[AlterraExecutor alloc] initWithWindowBounds:mainWindow.bounds];
overlay.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
[mainWindow addSubview:overlay];
}
});
}
