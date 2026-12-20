// Cross-build type checks only. Release builds import the official framework.
@class NSMutableURLRequest;
@interface NSError (UpdateError)
+(instancetype)errorWithDomain:(NSString*)s code:(NSInteger)c userInfo:(NSDictionary*)u;
-(NSInteger)code;
@end
@interface NSURL (UpdateURL)
-(NSString*)absoluteString;
@end
extern NSString *const NSLocalizedDescriptionKey;
typedef NSInteger SPUUpdateCheck;
enum {SPUUpdateCheckUpdates=0,SPUAppcastSigningValidationStatusSucceeded=1,SUNoUpdateError=1001};
@protocol SPUUpdaterDelegate @end
@interface SUAppcastItem:NSObject
@property(readonly) NSString *channel,*displayVersionString,*installationType;
@property(readonly) NSURL *fileURL;
@property(readonly) NSInteger signingValidationStatus;
@end
@interface SPUStandardUserDriver:NSObject
-(instancetype)initWithHostBundle:(NSBundle*)h delegate:(id)d;
@end
@interface SPUUpdater:NSObject
@property BOOL automaticallyChecksForUpdates,automaticallyDownloadsUpdates;
@property(readonly) BOOL canCheckForUpdates,sessionInProgress;
@property(readonly) NSDate *lastUpdateCheckDate;
-(instancetype)initWithHostBundle:(NSBundle*)h applicationBundle:(NSBundle*)a userDriver:(id)d delegate:(id)del;
-(NSURL*)clearFeedURLFromUserDefaults;
-(BOOL)startUpdater:(NSError**)e;
-(void)checkForUpdates;
-(void)resetUpdateCycleAfterShortDelay;
@end
