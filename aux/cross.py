from pathlib import Path
import subprocess,os,shutil
root=Path(__file__).resolve().parent.parent
out=root/'.objects'
out.mkdir(exist_ok=True)
zig=os.environ.get('ZIG') or shutil.which('zig')
if not zig:
    raise SystemExit('Installer Zig 0.14.1 ou définir ZIG avec le chemin de son exécutable.')
def stub(lib,classes='',functions='',symbols='',loc=None):
    path=loc or f'/System/Library/Frameworks/{lib}.framework/Versions/{"C" if lib in ("AppKit","Foundation") else "A"}/{lib}'
    names=['_'+s for s in functions.split()]+symbols.split()
    for cl in classes.split():
        names+=['_OBJC_CLASS_$_'+cl,'_OBJC_METACLASS_$_'+cl]
    (out/f'lib{lib}.tbd').write_text("""--- !tapi-tbd
tbd-version: 4
targets: [ arm64-macos ]
install-name: '%s'
exports:
  - targets: [ arm64-macos ]
    symbols: [ %s ]
...
"""%(path,', '.join("'"+n+"'" for n in names)))
stub('objc','NSObject',functions='objc_autorelease objc_terminate objc_unsafeClaimAutoreleasedReturnValue objc_msgSend objc_msgSendSuper2 objc_retain objc_release objc_retainAutoreleaseReturnValue objc_retainAutoreleasedReturnValue objc_autoreleaseReturnValue objc_retainBlock objc_storeStrong objc_autoreleasePoolPush objc_autoreleasePoolPop objc_opt_class objc_opt_isKindOfClass objc_opt_new objc_alloc objc_alloc_init objc_claimAutoreleasedReturnValue objc_retainAutorelease objc_enumerationMutation objc_exception_throw objc_begin_catch objc_end_catch objc_exception_rethrow objc_sync_enter objc_sync_exit __objc_personality_v0',symbols='__objc_empty_cache _OBJC_EHTYPE_$_NSObject',loc='/usr/lib/libobjc.A.dylib')
stub('Foundation','NSString NSNumber NSMutableData NSCharacterSet NSFileManager NSBundle NSProcessInfo NSISO8601DateFormatter NSUUID NSSet NSTask NSPipe NSFileHandle NSJSONSerialization NSError NSPropertyListSerialization NSThread NSValue NSNotificationCenter NSAutoreleasePool NSTimer NSOperationQueue NSLock',functions='NSHomeDirectory NSLog',symbols='')
stub('AppKit','NSApplication NSWindow NSMenu NSMenuItem NSWorkspace NSAlert NSOpenPanel NSRunningApplication NSScreen NSColor')
stub('WebKit','WKWebView WKWebViewConfiguration WKContentWorld WKWebsiteDataStore WKUserContentController')
stub('CoreGraphics',functions='CGEventTapCreate CGEventGetIntegerValueField CGEventTapEnable CGEventTapIsEnabled')
stub('ApplicationServices',functions='AXIsProcessTrusted AXIsProcessTrustedWithOptions',symbols='_kAXTrustedCheckOptionPrompt')
stub('CoreFoundation','NSArray NSMutableArray NSDictionary NSMutableDictionary NSData NSDate NSException NSNull NSURL NSMutableSet',functions='CFMachPortCreateRunLoopSource CFRunLoopGetMain CFRunLoopAddSource CFRunLoopRemoveSource CFMachPortInvalidate CFRelease',symbols='_OBJC_EHTYPE_$_NSException ___CFConstantStringClassReference _kCFRunLoopCommonModes')
subprocess.run([zig,'cc','-target','aarch64-macos.13.0','-Oz','-s','-fobjc-arc','-fblocks','-fobjc-exceptions','-fexceptions','-DT_CROSS','-Wall','-Wextra','-Wno-unused-parameter','-L'+str(out),'Taupe.m','-o',str(out/'Taupe'),*['-l'+lib for lib in 'objc Foundation AppKit WebKit CoreGraphics ApplicationServices CoreFoundation'.split()]],cwd=root,check=True)
