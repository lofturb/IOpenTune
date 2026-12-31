//
//  OTDownloads.h
//  OpenTune 9
//

#import <Foundation/Foundation.h>
#import "OTItem.h"

typedef void (^OTDownloadProgress)(double progress);
typedef void (^OTDownloadCompletion)(BOOL success, NSError *error, NSString *path);

// userInfo: itemId, progress (en curso) o success/path/error (al terminar).
extern NSString *const OTDownloadsDidChangeNotification;

@interface OTDownloads : NSObject

+ (instancetype)sharedDownloads;

- (BOOL)isDownloadingItem:(OTItem *)item;
- (void)downloadItem:(OTItem *)item
            progress:(OTDownloadProgress)progress
          completion:(OTDownloadCompletion)completion;
- (void)cancelItem:(OTItem *)item;

@end
