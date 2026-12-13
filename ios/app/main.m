#include <pthread.h>
#import <UIKit/UIKit.h>
#import <GLKit/GLKit.h>
#import <OpenGLES/ES2/gl.h>
#import <AVFoundation/AVFoundation.h>
#import <AVKit/AVKit.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <signal.h>
#include <execinfo.h>
#include <unistd.h>
#include <dlfcn.h>

static FILE *g_logFile = NULL;
static int g_argc = 0;
static char **g_argv = NULL;

void kam_trace(const char *msg) {
  if (g_logFile) {
    fprintf(g_logFile, "[TRACE] %s\n", msg ? msg : "?");
    fflush(g_logFile);
  }
  NSLog(@"[TRACE] %s", msg ? msg : "?");
}

static void boot_log(const char *msg) {
  if (g_logFile) {
    fprintf(g_logFile, "%s\n", msg);
    fflush(g_logFile);
  }
  NSLog(@"%s", msg ? msg : "?");
}

static UIViewController *g_rootVC = nil;
static NSString *g_logsDir = nil;
static NSString *g_latestLogPath = nil;
static NSString *g_crashFlagPath = nil;

static void share_file_at_path(NSString *path) {
  if (!path || ![[NSFileManager defaultManager] fileExistsAtPath:path] || !g_rootVC) return;
  NSURL *url = [NSURL fileURLWithPath:path];
  dispatch_async(dispatch_get_main_queue(), ^{
    UIActivityViewController *avc = [[UIActivityViewController alloc] initWithActivityItems:@[url] applicationActivities:nil];
    avc.popoverPresentationController.sourceView = g_rootVC.view;
    avc.popoverPresentationController.sourceRect = CGRectMake(g_rootVC.view.bounds.size.width / 2, 60, 1, 1);
    [g_rootVC presentViewController:avc animated:YES completion:nil];
  });
}

static void check_previous_crash(void) {
  NSFileManager *fm = [NSFileManager defaultManager];
  if (!g_crashFlagPath || ![fm fileExistsAtPath:g_crashFlagPath]) return;
  NSString *prevCrash = [NSString stringWithContentsOfFile:g_crashFlagPath encoding:NSUTF8StringEncoding error:nil];
  [fm removeItemAtPath:g_crashFlagPath error:nil];
  if (prevCrash.length == 0) return;

  NSString *savedCrashPath = [g_logsDir stringByAppendingPathComponent:@"last_crash.log"];
  [prevCrash writeToFile:savedCrashPath atomically:YES encoding:NSUTF8StringEncoding error:nil];

  dispatch_async(dispatch_get_main_queue(), ^{
    UIAlertController *ac = [UIAlertController alertControllerWithTitle:@"Previous Session Crashed"
                                                                message:@"A crash log was captured from the last session. Share it to report the issue?"
                                                         preferredStyle:UIAlertControllerStyleAlert];
    [ac addAction:[UIAlertAction actionWithTitle:@"Share Log" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
      (void)a;
      share_file_at_path(savedCrashPath);
    }]];
    [ac addAction:[UIAlertAction actionWithTitle:@"Dismiss" style:UIAlertActionStyleCancel handler:nil]];
    [g_rootVC presentViewController:ac animated:YES completion:nil];
  });
}

static void crash_handler(int sig) {
  if (g_logFile) {
    fprintf(g_logFile, "\n=== CRASH SIGNAL %d ===\n", sig);
    void *bt[40];
    int n = backtrace(bt, 40);
    for (int i = 0; i < n; i++) {
      Dl_info info;
      if (dladdr(bt[i], &info)) {
        fprintf(g_logFile, "#%d %p %s + 0x%lx (%s)\n", i, bt[i],
                info.dli_sname ? info.dli_sname : "?",
                (unsigned long)((uintptr_t)bt[i] - (uintptr_t)info.dli_fbase),
                info.dli_fname ? strrchr(info.dli_fname, '/') + 1 : "?");
      } else {
        fprintf(g_logFile, "#%d %p\n", i, bt[i]);
      }
    }
    fflush(g_logFile);
  }
  if (g_latestLogPath && g_crashFlagPath) {
    [[NSFileManager defaultManager] copyItemAtPath:g_latestLogPath toPath:g_crashFlagPath error:nil];
  }
  signal(sig, SIG_DFL);
  raise(sig);
}

static void objc_exception_handler(NSException *exc) {
  if (g_logFile) {
    fprintf(g_logFile, "\n=== OBJC EXCEPTION ===\nName: %s\nReason: %s\nStack:\n%s\n",
            [[exc name] UTF8String], [[exc reason] UTF8String],
            [[[exc callStackSymbols] componentsJoinedByString:@"\n"] UTF8String]);
    fflush(g_logFile);
  }
  if (g_latestLogPath && g_crashFlagPath) {
    [[NSFileManager defaultManager] copyItemAtPath:g_latestLogPath toPath:g_crashFlagPath error:nil];
  }
}

static void setup_logging(void) {
  NSFileManager *fm = [NSFileManager defaultManager];
  NSString *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
  g_logsDir = [[docs stringByAppendingPathComponent:@"gamedata"] stringByAppendingPathComponent:@"Logs"];
  [fm createDirectoryAtPath:g_logsDir withIntermediateDirectories:YES attributes:nil error:nil];

  NSDateFormatter *df = [[NSDateFormatter alloc] init];
  df.dateFormat = @"yyyy-MM-dd_HH-mm-ss";
  NSString *stamp = [df stringFromDate:[NSDate date]];
  NSString *sessionPath = [g_logsDir stringByAppendingPathComponent:[NSString stringWithFormat:@"session_%@.log", stamp]];
  g_latestLogPath = [g_logsDir stringByAppendingPathComponent:@"latest.log"];
  g_crashFlagPath = [g_logsDir stringByAppendingPathComponent:@".crash_pending"];

  g_logFile = fopen([g_latestLogPath UTF8String], "w");
  if (g_logFile) {
    setvbuf(g_logFile, NULL, _IONBF, 0);
  }
  NSSetUncaughtExceptionHandler(&objc_exception_handler);
  signal(SIGSEGV, crash_handler);
  signal(SIGBUS, crash_handler);
  signal(SIGABRT, crash_handler);
  signal(SIGILL, crash_handler);
  signal(SIGFPE, crash_handler);
  signal(SIGTRAP, crash_handler);
  boot_log("[1] KaM Remake iOS Logging initialized.");
  (void)sessionPath;
}

typedef struct {
  void (*ShowMessage)(const char *title, const char *text);
  void (*ClipboardSet)(const char *text);
  const char *(*ClipboardGet)(void);
  void (*OpenURL)(const char *url);
  void (*Quit)(void);
  void (*PlayVideo)(const char *path, int volume, int stretch);
  void (*StopVideo)(void);
} kam_host_callbacks;

extern void PASCALMAIN(void);
extern void initialize_gl4es(void);
extern void kam_set_callbacks(kam_host_callbacks *cb);
extern int kam_init(const char *dataDir, int width, int height);
extern void kam_frame(void);
extern void kam_resize(int width, int height);
extern void kam_pause(void);
extern void kam_resume(void);
extern void kam_shutdown(void);
extern void kam_touch(int action, int count, float x0, float y0, float x1, float y1);
extern void kam_key(int action, int vk, int shift);
extern void kam_char(int ch);
extern int kam_text_input_active(void);
extern void kam_video_finished(void);

static char *g_clipBuf = NULL;

static void cb_show_message(const char *title, const char *text) {
  char buf[1024];
  snprintf(buf, sizeof(buf), "[ShowMessage] %s: %s", title ? title : "", text ? text : "");
  boot_log(buf);
  NSString *t = title ? [NSString stringWithUTF8String:title] : @"KaM Remake";
  NSString *m = text ? [NSString stringWithUTF8String:text] : @"";
  dispatch_async(dispatch_get_main_queue(), ^{
    UIAlertController *ac = [UIAlertController alertControllerWithTitle:t message:m preferredStyle:UIAlertControllerStyleAlert];
    [ac addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
    [g_rootVC presentViewController:ac animated:YES completion:nil];
  });
}

static void cb_clipboard_set(const char *text) { if (text) [UIPasteboard generalPasteboard].string = [NSString stringWithUTF8String:text]; }
static const char *cb_clipboard_get(void) {
  NSString *s = [UIPasteboard generalPasteboard].string;
  free(g_clipBuf); g_clipBuf = NULL;
  if (s) g_clipBuf = strdup([s UTF8String]);
  return g_clipBuf ? g_clipBuf : "";
}
static void cb_open_url(const char *url) {
  if (!url) return;
  NSURL *u = [NSURL URLWithString:[NSString stringWithUTF8String:url]];
  if (u) dispatch_async(dispatch_get_main_queue(), ^{ [[UIApplication sharedApplication] openURL:u options:@{} completionHandler:nil]; });
}
static void cb_quit(void) { boot_log("[Callback] Quit requested"); exit(0); }
static BOOL g_videoFinishedSent = NO;
static void notify_video_finished_once(void) {
  if (g_videoFinishedSent) return;
  g_videoFinishedSent = YES;
  kam_video_finished();
}

@interface KaMPlayerViewController : AVPlayerViewController
@end
@implementation KaMPlayerViewController
- (void)viewDidDisappear:(BOOL)animated {
  [super viewDidDisappear:animated];
  notify_video_finished_once();
}
@end

@interface KaMVideoDismissObserver : NSObject
@end
@implementation KaMVideoDismissObserver
- (void)playerDidFinish:(NSNotification *)n {
  (void)n;
  dispatch_async(dispatch_get_main_queue(), ^{
    if (g_rootVC.presentedViewController) {
      [g_rootVC dismissViewControllerAnimated:YES completion:^{
        notify_video_finished_once();
      }];
    } else {
      notify_video_finished_once();
    }
  });
}
@end
static KaMVideoDismissObserver *g_vidObserver = nil;

static void cb_play_video(const char *path, int volume, int stretch) {
  (void)stretch;
  boot_log([[NSString stringWithFormat:@"[Callback] PlayVideo: %s (vol=%d)", path ? path : "", volume] UTF8String]);
  if (!path || !path[0]) { kam_video_finished(); return; }
  NSString *nsPath = [NSString stringWithUTF8String:path];
  NSString *mp4Alt = [[nsPath stringByDeletingPathExtension] stringByAppendingPathExtension:@"mp4"];
  if ([[NSFileManager defaultManager] fileExistsAtPath:mp4Alt]) {
    nsPath = mp4Alt;
  }
  if (![[NSFileManager defaultManager] fileExistsAtPath:nsPath] || !g_rootVC) {
    boot_log([[NSString stringWithFormat:@"[Callback] Video file missing: %@", nsPath] UTF8String]);
    kam_video_finished();
    return;
  }
  float fvol = (volume > 100) ? 1.0f : (volume < 0 ? 1.0f : (volume / 100.0f));
  dispatch_async(dispatch_get_main_queue(), ^{
    if (!g_vidObserver) g_vidObserver = [[KaMVideoDismissObserver alloc] init];
    g_videoFinishedSent = NO;
    NSURL *url = [NSURL fileURLWithPath:nsPath];
    AVPlayer *player = [AVPlayer playerWithURL:url];
    player.volume = fvol;
    KaMPlayerViewController *pvc = [[KaMPlayerViewController alloc] init];
    pvc.player = player;
    pvc.modalPresentationStyle = UIModalPresentationFullScreen;
    [[NSNotificationCenter defaultCenter] removeObserver:g_vidObserver];
    [[NSNotificationCenter defaultCenter] addObserver:g_vidObserver
                                             selector:@selector(playerDidFinish:)
                                                 name:AVPlayerItemDidPlayToEndTimeNotification
                                               object:player.currentItem];
    if (g_rootVC.presentedViewController) {
      [g_rootVC dismissViewControllerAnimated:NO completion:^{
        [g_rootVC presentViewController:pvc animated:YES completion:^{ [player play]; }];
      }];
    } else {
      [g_rootVC presentViewController:pvc animated:YES completion:^{
        [player play];
      }];
    }
  });
}

static void cb_stop_video(void) {
  dispatch_async(dispatch_get_main_queue(), ^{
    if (g_rootVC.presentedViewController) {
      [g_rootVC dismissViewControllerAnimated:NO completion:^{
        notify_video_finished_once();
      }];
    } else {
      notify_video_finished_once();
    }
  });
}

extern void gl4es_glEnableClientStateIndexed(unsigned int array, unsigned int index);
extern void gl4es_glDisableClientStateIndexed(unsigned int array, unsigned int index);
void gl4es_glEnableClientStatei(unsigned int array, unsigned int index) { gl4es_glEnableClientStateIndexed(array, index); }
void gl4es_glDisableClientStatei(unsigned int array, unsigned int index) { gl4es_glDisableClientStateIndexed(array, index); }

static void *pascal_init_thread(void *arg);
@interface KaMViewController : GLKViewController <UIKeyInput>
@property (nonatomic, strong) EAGLContext *glContext;
@property (nonatomic, strong) NSMutableArray<UITouch *> *activeTouches;
@property (nonatomic, assign) BOOL engineInitialized;
@property (nonatomic, assign) BOOL dataReady;
@property (nonatomic, assign) int lastW, lastH;
@property (nonatomic, strong) NSString *dataDir;
@end

@implementation KaMViewController

- (void)onDebugLogGesture { share_file_at_path(g_latestLogPath); }
- (BOOL)prefersStatusBarHidden { return YES; }
- (UIRectEdge)preferredScreenEdgesDeferringSystemGestures { return UIRectEdgeAll; }

- (void)loadView {
  boot_log("[3a] KaMViewController loadView");
  self.glContext = [[EAGLContext alloc] initWithAPI:kEAGLRenderingAPIOpenGLES2];
  [EAGLContext setCurrentContext:self.glContext];
  GLKView *glView = [[GLKView alloc] initWithFrame:[UIScreen mainScreen].bounds context:self.glContext];
  glView.drawableColorFormat = GLKViewDrawableColorFormatRGBA8888;
  glView.drawableDepthFormat = GLKViewDrawableDepthFormat24;
  glView.drawableStencilFormat = GLKViewDrawableStencilFormat8;
  glView.contentScaleFactor = 1.0;
  glView.multipleTouchEnabled = YES;
  self.view = glView;

  UILabel *lbl = [[UILabel alloc] initWithFrame:CGRectMake(20, 40, 600, 120)];
  lbl.tag = 999;
  lbl.numberOfLines = 0;
  lbl.textColor = [UIColor whiteColor];
  lbl.font = [UIFont boldSystemFontOfSize:18];
  lbl.text = @"KaM Remake iOS: Starting...";
  [glView addSubview:lbl];
}

static void normalize_gamedata_casing(NSString *dst) {
  NSFileManager *fm = [NSFileManager defaultManager];
  NSString *dataDir = [dst stringByAppendingPathComponent:@"data"];
  NSString *lowerSprites = [dataDir stringByAppendingPathComponent:@"sprites"];
  NSString *upperSprites = [dataDir stringByAppendingPathComponent:@"Sprites"];
  if ([fm fileExistsAtPath:lowerSprites]) {
    NSString *tmpSprites = [dataDir stringByAppendingPathComponent:@"Sprites_tmp_rename"];
    [fm moveItemAtPath:lowerSprites toPath:tmpSprites error:nil];
    [fm moveItemAtPath:tmpSprites toPath:upperSprites error:nil];
    boot_log("[4a] Auto-renamed data/sprites -> data/Sprites");
  }
}

- (NSString *)prepareGameData {
  NSFileManager *fm = [NSFileManager defaultManager];
  NSString *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
  NSString *dst = [docs stringByAppendingPathComponent:@"gamedata"];
  NSString *src = [[[NSBundle mainBundle] bundlePath] stringByAppendingPathComponent:@"gamedata"];

  if ([fm fileExistsAtPath:[src stringByAppendingPathComponent:@"data"]]) {
    boot_log("[4] Copying bundled gamedata to Documents/gamedata...");
    [fm createDirectoryAtPath:dst withIntermediateDirectories:YES attributes:nil error:nil];
    for (NSString *item in [fm contentsOfDirectoryAtPath:src error:nil]) {
      NSString *sItem = [src stringByAppendingPathComponent:item];
      NSString *dItem = [dst stringByAppendingPathComponent:item];
      if (![fm fileExistsAtPath:dItem]) [fm copyItemAtPath:sItem toPath:dItem error:nil];
    }
  } else {
    [fm createDirectoryAtPath:dst withIntermediateDirectories:YES attributes:nil error:nil];
  }

  normalize_gamedata_casing(dst);
  self.dataReady = [fm fileExistsAtPath:[dst stringByAppendingPathComponent:@"data"]];
  char msg[512];
  snprintf(msg, sizeof(msg), "[4] dataDir=%s (ready=%d)", [dst UTF8String], self.dataReady ? 1 : 0);
  boot_log(msg);
  return dst;
}

- (void)viewDidLoad {
  [super viewDidLoad];
  boot_log("[3b] KaMViewController viewDidLoad");
  self.activeTouches = [NSMutableArray array];
  self.preferredFramesPerSecond = 60;

  UILabel *lbl = [self.view viewWithTag:999];
  lbl.text = @"Step 1: Calling PASCALMAIN()...";
  boot_log("[3c] Calling PASCALMAIN()...");
  lbl.text = @"Step 2: PASCALMAIN OK! Preparing game data...";

  static kam_host_callbacks cb = {
    cb_show_message, cb_clipboard_set, cb_clipboard_get,
    cb_open_url, cb_quit, cb_play_video, cb_stop_video
  };
  kam_set_callbacks(&cb);
  UITapGestureRecognizer *logTap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(onDebugLogGesture)];
  logTap.numberOfTouchesRequired = 3;
  logTap.numberOfTapsRequired = 3;
  [self.view addGestureRecognizer:logTap];
  check_previous_crash();
  self.dataDir = [self prepareGameData];
  if (self.dataReady) [lbl removeFromSuperview]; else lbl.text = @"Missing Game Data in Files -> KaM Remake -> gamedata";
}

- (void)viewDidLayoutSubviews {
  [super viewDidLayoutSubviews];
  CGFloat scale = self.view.contentScaleFactor;
  int w = (int)round(self.view.bounds.size.width * scale);
  int h = (int)round(self.view.bounds.size.height * scale);
  if (w <= 0 || h <= 0) return;

  if (!self.dataReady) {
    if (!self.engineInitialized) {
      self.engineInitialized = YES;
      cb_show_message("Missing Game Data", "Copy 'data', 'Campaigns', 'Maps', 'MapsMP', 'Music', 'Sounds', 'Tutorials' into Files -> On My iPad -> KaM Remake -> gamedata, then restart.");
    }
    return;
  }

  [EAGLContext setCurrentContext:self.glContext];
  if (!self.engineInitialized) {
    self.lastW = w; self.lastH = h;
    self.engineInitialized = YES;
    char msg[256];
    snprintf(msg, sizeof(msg), "[5] Calling kam_init(%dx%d)...", w, h);
    boot_log(msg);
    setenv("LIBGL_GLES", "/System/Library/Frameworks/OpenGLES.framework/OpenGLES", 1);
    setenv("LIBGL_ES", "2", 1);
    setenv("LIBGL_BATCH", "1", 1);
    setenv("LIBGL_NOBANNER", "1", 1);
    boot_log("[5a] Calling initialize_gl4es()...");
    initialize_gl4es();
    boot_log("[5b] initialize_gl4es() OK! Calling kam_init...");
    int ok = kam_init([self.dataDir UTF8String], w, h);
    snprintf(msg, sizeof(msg), "[6] kam_init returned %d", ok);
    boot_log(msg);
  } else if (w != self.lastW || h != self.lastH) {
    self.lastW = w; self.lastH = h;
    kam_resize(w, h);
  }
}

- (void)glkView:(GLKView *)view drawInRect:(CGRect)rect {
  (void)view; (void)rect;
  if (!self.engineInitialized || !self.dataReady) {
    glClearColor(0.15f, 0.35f, 0.65f, 1.0f);
    glClear(GL_COLOR_BUFFER_BIT);
    return;
  }
  static int frameCount = 0;
  if (frameCount < 3) {
    char msg[64];
    snprintf(msg, sizeof(msg), "[7] Rendering frame %d", frameCount);
    boot_log(msg);
  }
  kam_frame();
  if (frameCount < 3) {
    boot_log("[8] kam_frame OK");
    frameCount++;
  }
  BOOL wantText = kam_text_input_active() != 0;
  if (wantText && !self.isFirstResponder) [self becomeFirstResponder];
  else if (!wantText && self.isFirstResponder) [self resignFirstResponder];
}

- (void)sendTouchAction:(int)action {
  int count = (int)self.activeTouches.count;
  if (count == 0 || !self.dataReady) return;
  CGFloat scale = self.view.contentScaleFactor;
  CGPoint p0 = [self.activeTouches[0] locationInView:self.view];
  CGPoint p1 = count > 1 ? [self.activeTouches[1] locationInView:self.view] : p0;
  kam_touch(action, count, (float)(p0.x * scale), (float)(p0.y * scale), (float)(p1.x * scale), (float)(p1.y * scale));
}

- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
  (void)event;
  for (UITouch *t in touches) {
    if (![self.activeTouches containsObject:t]) {
      [self.activeTouches addObject:t];
      [self sendTouchAction:(self.activeTouches.count == 1) ? 0 : 5];
    }
  }
}
- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
  (void)touches; (void)event;
  if (self.activeTouches.count > 0) [self sendTouchAction:1];
}
- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
  (void)event;
  for (UITouch *t in touches) {
    if ([self.activeTouches containsObject:t]) {
      [self sendTouchAction:(self.activeTouches.count == 1) ? 2 : 6];
      [self.activeTouches removeObject:t];
    }
  }
}
- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
  (void)event;
  if (self.activeTouches.count > 0) [self sendTouchAction:3];
  for (UITouch *t in touches) [self.activeTouches removeObject:t];
}

- (BOOL)canBecomeFirstResponder { return YES; }
- (BOOL)hasText { return YES; }
- (void)insertText:(NSString *)text {
  for (NSUInteger i = 0; i < text.length; i++) {
    unichar ch = [text characterAtIndex:i];
    if (ch == '\n' || ch == '\r') { kam_key(0, 13, 0); kam_key(1, 13, 0); }
    else kam_char((int)ch);
  }
}
- (void)deleteBackward { kam_key(0, 8, 0); kam_key(1, 8, 0); }
@end

static void *pascal_init_thread(void *arg) {
  (void)arg;
  boot_log("[BG] Calling PASCALMAIN() in background thread...");
  PASCALMAIN();
  return NULL;
}

@interface SceneDelegate : UIResponder <UIWindowSceneDelegate>
@property (nonatomic, strong) UIWindow *window;
@end

@implementation SceneDelegate
- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)connectionOptions {
  (void)session; (void)connectionOptions;
  boot_log("[2c] SceneDelegate willConnectToSession");
  UIWindowScene *ws = (UIWindowScene *)scene;
  self.window = [[UIWindow alloc] initWithWindowScene:ws];
  self.window.backgroundColor = [UIColor systemBlueColor];
  KaMViewController *vc = [[KaMViewController alloc] init];
  g_rootVC = vc;
  self.window.rootViewController = vc;
  [self.window makeKeyAndVisible];
  boot_log("[2d] Window visible!");
}
- (void)sceneDidBecomeActive:(UIScene *)scene { (void)scene; if (g_rootVC) kam_resume(); }
- (void)sceneWillResignActive:(UIScene *)scene { (void)scene; if (g_rootVC) kam_pause(); }
@end

@interface AppDelegate : UIResponder <UIApplicationDelegate>
@end

@implementation AppDelegate
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
  (void)application; (void)launchOptions;
  boot_log("[2] AppDelegate didFinishLaunchingWithOptions");
  [[AVAudioSession sharedInstance] setCategory:AVAudioSessionCategoryAmbient error:nil];
  [[AVAudioSession sharedInstance] setActive:YES error:nil];
  return YES;
}
- (UISceneConfiguration *)application:(UIApplication *)application configurationForConnectingSceneSession:(UISceneSession *)connectingSceneSession options:(UISceneConnectionOptions *)options {
  (void)application; (void)options;
  return [[UISceneConfiguration alloc] initWithName:@"Default Configuration" sessionRole:connectingSceneSession.role];
}
- (void)applicationWillTerminate:(UIApplication *)application { (void)application; if (g_rootVC) kam_shutdown(); }
@end

int main(int argc, char *argv[]) {
  @autoreleasepool {
    setup_logging();
    boot_log("[1b] Entering UIApplicationMain...");
    return UIApplicationMain(argc, argv, nil, NSStringFromClass([AppDelegate class]));
  }
}
