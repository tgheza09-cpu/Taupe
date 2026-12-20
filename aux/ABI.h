// Declaration subset for the arm64 cross-build only. On macOS use the system SDK.
#import <objc/NSObject.h>
typedef double NSTimeInterval;
typedef struct {double x,y;} CGPoint;
typedef struct {double width,height;} NSSize;
typedef struct {CGPoint origin;NSSize size;} NSRect;
#define NSMakeRect(x,y,w,h) ((NSRect){{x,y},{w,h}})
#define NSMakeSize(w,h) ((NSSize){w,h})
#define NSUTF8StringEncoding 4
#define NSNotFound __LONG_MAX__
@protocol NSFastEnumeration
-(NSUInteger)countByEnumeratingWithState:(void*)s objects:(id __unsafe_unretained *)p count:(NSUInteger)c;
@end
@class NSString, NSMutableArray, NSArray, NSDictionary, NSURL, NSError, NSData, NSCharacterSet, NSNotification, NSMenuItem, NSWindow, WKUserContentController, WKScriptMessage;
@interface NSNumber : NSObject
+(instancetype)numberWithUnsignedInteger:(NSUInteger)x;
+(instancetype)numberWithInteger:(NSInteger)x;
+(instancetype)numberWithInt:(int)x;
+(instancetype)numberWithUnsignedInt:(unsigned int)x;
+(instancetype)numberWithLong:(long)x;
+(instancetype)numberWithUnsignedLong:(unsigned long)x;
+(instancetype)numberWithLongLong:(long long)x;
+(instancetype)numberWithUnsignedLongLong:(unsigned long long)x;
+(instancetype)numberWithDouble:(double)x;
+(instancetype)numberWithFloat:(float)x;
+(instancetype)numberWithBool:(BOOL)x;
-(BOOL)boolValue;
-(NSInteger)integerValue;
-(unsigned long long)unsignedLongLongValue;
-(double)doubleValue;
-(NSInteger)compare:(NSNumber*)x;
@end
@interface NSNull:NSObject
+(instancetype)null;
@end
@interface NSString:NSObject
+(instancetype)stringWithFormat:(NSString*)fmt,... __attribute__((format(__NSString__,1,2)));
+(instancetype)stringWithUTF8String:(const char*)str;
-(instancetype)initWithData:(NSData*)data encoding:(NSUInteger)enc;
-(instancetype)initWithBytes:(const void*)b length:(NSUInteger)n encoding:(NSUInteger)enc;
-(const char*)UTF8String;
-(const char*)fileSystemRepresentation;
-(NSUInteger)length;
-(BOOL)hasPrefix:(NSString*)s;
-(BOOL)hasSuffix:(NSString*)s;
-(BOOL)containsString:(NSString*)s;
-(NSString*)lowercaseString;
-(NSString*)lastPathComponent;
-(NSString*)stringByDeletingLastPathComponent;
-(NSString*)stringByDeletingPathExtension;
-(NSString*)pathExtension;
-(NSString*)stringByAppendingPathComponent:(NSString*)s;
-(NSString*)stringByAppendingString:(NSString*)s;
-(NSString*)stringByTrimmingCharactersInSet:(NSCharacterSet*)s;
-(NSArray*)componentsSeparatedByString:(NSString*)s;
-(NSArray*)componentsSeparatedByCharactersInSet:(NSCharacterSet*)s;
-(NSData*)dataUsingEncoding:(NSUInteger)e;
-(NSString*)substringToIndex:(NSUInteger)n;
-(NSString*)substringFromIndex:(NSUInteger)n;
-(NSInteger)compare:(NSString*)s;
-(double)doubleValue;
-(unsigned long long)longLongValue;
@end
extern NSString* NSHomeDirectory(void);
@interface NSCharacterSet:NSObject
+(instancetype)whitespaceAndNewlineCharacterSet;
@end
@interface NSArray:NSObject<NSFastEnumeration>
+(instancetype)arrayWithObjects:(const id[])o count:(NSUInteger)n;
-(NSUInteger)count;
-(id)objectAtIndexedSubscript:(NSUInteger)n;
-(id)firstObject;
-(id)lastObject;
-(BOOL)containsObject:(id)o;
-(NSString*)componentsJoinedByString:(NSString*)s;
@end
@interface NSMutableArray:NSArray
-(void)addObject:(id)o;
-(void)insertObject:(id)o atIndex:(NSUInteger)i;
-(void)removeLastObject;
-(void)sortUsingComparator:(NSInteger (^)(id,id))cb;
@end
@interface NSDictionary:NSObject<NSFastEnumeration>
+(instancetype)dictionaryWithObjects:(const id[])o forKeys:(const id[])k count:(NSUInteger)n;
+(instancetype)dictionaryWithContentsOfFile:(NSString*)s;
-(id)objectForKeyedSubscript:(id)key;
-(NSArray*)allValues;
@end
@interface NSMutableDictionary:NSDictionary
-(void)setObject:(id)obj forKeyedSubscript:(id)key;
-(void)removeObjectForKey:(id)key;
@end
@interface NSMutableSet:NSObject
-(void)addObject:(id)o;
-(BOOL)containsObject:(id)o;
@end
@interface NSURL:NSObject
+(instancetype)fileURLWithPath:(NSString*)path;
+(instancetype)URLWithString:(NSString*)s;
-(NSString*)path;
-(BOOL)isFileURL;
@end
@interface NSData:NSObject
+(instancetype)dataWithContentsOfFile:(NSString*)p;
+(instancetype)dataWithBytes:(const void*)p length:(NSUInteger)n;
-(NSUInteger)length;
-(const void*)bytes;
-(BOOL)writeToFile:(NSString*)p atomically:(BOOL)a;
@end
@interface NSJSONSerialization:NSObject
+(id)JSONObjectWithData:(NSData*)d options:(NSUInteger)o error:(NSError**)e;
+(NSData*)dataWithJSONObject:(id)o options:(NSUInteger)n error:(NSError**)e;
@end
@interface NSError:NSObject
-(NSString*)localizedDescription;
@end
@interface NSException:NSObject
+(instancetype)exceptionWithName:(NSString*)n reason:(NSString*)r userInfo:(NSDictionary*)u;
-(NSString*)reason;
@end
@interface NSFileManager:NSObject
+(instancetype)defaultManager;
-(BOOL)createDirectoryAtPath:(NSString*)p withIntermediateDirectories:(BOOL)i attributes:(NSDictionary*)a error:(NSError**)e;
-(BOOL)removeItemAtPath:(NSString*)p error:(NSError**)e;
-(NSArray*)contentsOfDirectoryAtPath:(NSString*)p error:(NSError**)e;
-(BOOL)trashItemAtURL:(NSURL*)url resultingItemURL:(NSURL**)res error:(NSError**)e;
-(BOOL)isExecutableFileAtPath:(NSString*)s;
@end
@interface NSUUID:NSObject
+(instancetype)UUID;
-(NSString*)UUIDString;
@end
@interface NSDate:NSObject
+(instancetype)date;
@end
@interface NSISO8601DateFormatter:NSObject
-(NSString*)stringFromDate:(NSDate*)d;
@end
@interface NSProcessInfo:NSObject
+(instancetype)processInfo;
-(double)systemUptime;
-(NSString*)operatingSystemVersionString;
-(NSDictionary*)environment;
@end
@interface NSBundle:NSObject
+(instancetype)mainBundle;
-(NSString*)resourcePath;
-(NSString*)bundlePath;
-(id)objectForInfoDictionaryKey:(NSString*)k;
@end
@interface NSFileHandle:NSObject
+(instancetype)fileHandleWithNullDevice;
+(instancetype)fileHandleForWritingAtPath:(NSString*)p;
-(void)closeFile;
@end
@interface NSTask:NSObject
-(void)setExecutableURL:(NSURL*)p;
-(void)setCurrentDirectoryURL:(NSURL*)p;
-(void)setArguments:(NSArray*)a;
-(void)setEnvironment:(NSDictionary*)d;
-(void)setStandardOutput:(id)o;
-(void)setStandardError:(id)o;
-(void)setStandardInput:(id)o;
-(BOOL)launchAndReturnError:(NSError**)err;
-(BOOL)isRunning;
-(int)processIdentifier;
-(int)terminationStatus;
-(void)terminate;
-(void)waitUntilExit;
@end
@interface NSMenu:NSObject
-(instancetype)initWithTitle:(NSString*)s;
-(NSMenuItem*)addItemWithTitle:(NSString*)t action:(SEL)a keyEquivalent:(NSString*)k;
@end
@interface NSMenuItem:NSObject
-(void)setSubmenu:(NSMenu*)m;
@end
@interface NSApplication:NSObject
+(instancetype)sharedApplication;
-(void)setDelegate:(id)d;
-(BOOL)setActivationPolicy:(NSInteger)n;
-(void)setMainMenu:(NSMenu*)m;
-(void)activateIgnoringOtherApps:(BOOL)b;
-(void)run;
-(void)terminate:(id)o;
@end
@interface NSWindow:NSObject
-(void)setDelegate:(id)delegate;
-(instancetype)initWithContentRect:(NSRect)r styleMask:(NSUInteger)m backing:(NSUInteger)b defer:(BOOL)d;
-(void)setTitle:(NSString*)s;
-(void)setContentMinSize:(NSSize)s;
-(void)setContentView:(id)o;
-(void)setReleasedWhenClosed:(BOOL)b;
-(void)center;
-(void)makeKeyAndOrderFront:(id)o;
-(void)toggleFullScreen:(id)o;
-(NSUInteger)styleMask;
-(BOOL)isKeyWindow;
@end
@interface NSOpenPanel:NSObject
+(instancetype)openPanel;
-(void)setCanChooseDirectories:(BOOL)b;
-(void)setCanChooseFiles:(BOOL)b;
-(NSInteger)runModal;
-(NSURL*)URL;
@end
@interface NSAlert:NSObject
-(void)setMessageText:(NSString*)t;
-(void)setInformativeText:(NSString*)t;
-(id)addButtonWithTitle:(NSString*)t;
-(NSInteger)runModal;
@end
@interface NSWorkspace:NSObject
+(instancetype)sharedWorkspace;
-(BOOL)openURL:(NSURL*)url;
-(void)activateFileViewerSelectingURLs:(NSArray*)urls;
@end
@interface NSRunningApplication:NSObject
+(NSArray*)runningApplicationsWithBundleIdentifier:(NSString*)s;
@end
@interface WKWebsiteDataStore:NSObject
+(instancetype)nonPersistentDataStore;
@end
@interface WKContentWorld:NSObject
+(instancetype)pageWorld;
@end
@interface WKUserContentController:NSObject
-(void)addScriptMessageHandlerWithReply:(id)handler contentWorld:(WKContentWorld*)w name:(NSString*)n;
@end
@interface WKWebViewConfiguration:NSObject
-(WKUserContentController*)userContentController;
-(void)setWebsiteDataStore:(WKWebsiteDataStore*)store;
@end
@interface WKWebView:NSObject
-(instancetype)initWithFrame:(NSRect)f configuration:(WKWebViewConfiguration*)c;
-(void)setNavigationDelegate:(id)d;
-(id)loadFileURL:(NSURL*)url allowingReadAccessToURL:(NSURL*)read;
-(void)evaluateJavaScript:(NSString*)s completionHandler:(void(^)(id,NSError*))h;
-(NSURL*)URL;
@end
@interface WKFrameInfo:NSObject
-(BOOL)isMainFrame;
@end
@interface WKScriptMessage:NSObject
-(WKFrameInfo*)frameInfo;
-(WKWebView*)webView;
-(id)body;
@end
@interface NSURLRequest:NSObject
-(NSURL*)URL;
@end
@interface WKNavigationAction:NSObject
-(NSURLRequest*)request;
@end
typedef NSInteger WKNavigationActionPolicy;
typedef NSUInteger NSApplicationTerminateReply;
@protocol NSWindowDelegate @end
@protocol NSApplicationDelegate @end
@protocol WKNavigationDelegate @end
@protocol WKScriptMessageHandlerWithReply @end
typedef void *CGEventRef,*CGEventTapProxy,*CFMachPortRef,*CFRunLoopSourceRef,*CFRunLoopRef;
typedef unsigned int CGEventType;
typedef const void *CFDictionaryRef;
typedef const void *CFStringRef;
extern BOOL AXIsProcessTrusted(void);
extern BOOL AXIsProcessTrustedWithOptions(CFDictionaryRef);
extern const CFStringRef kAXTrustedCheckOptionPrompt,kCFRunLoopCommonModes;
extern CFMachPortRef CGEventTapCreate(unsigned,unsigned,unsigned,unsigned long long,CGEventRef(*)(CGEventTapProxy,CGEventType,CGEventRef,void*),void*);
extern long long CGEventGetIntegerValueField(CGEventRef,unsigned);
extern void CGEventTapEnable(CFMachPortRef,BOOL);
extern BOOL CGEventTapIsEnabled(CFMachPortRef);
extern CFRunLoopSourceRef CFMachPortCreateRunLoopSource(void*,CFMachPortRef,long);
extern CFRunLoopRef CFRunLoopGetMain(void);
extern void CFRunLoopAddSource(CFRunLoopRef,CFRunLoopSourceRef,CFStringRef);
extern void CFRunLoopRemoveSource(CFRunLoopRef,CFRunLoopSourceRef,CFStringRef);
extern void CFMachPortInvalidate(CFMachPortRef);
extern void CFRelease(const void*);
