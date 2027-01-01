//
//  OTLocalMedia.m
//  OpenTune 9
//

#import "OTLocalMedia.h"
#import <AVFoundation/AVFoundation.h>
#import <CommonCrypto/CommonDigest.h>
#import <math.h>

static NSMutableDictionary *gDurationCache = nil;

static NSString *OTLocalSHA1(NSString *string)
{
    const char *cstr = [string UTF8String];
    unsigned char digest[CC_SHA1_DIGEST_LENGTH];
    CC_SHA1(cstr, (CC_LONG)strlen(cstr), digest);
    NSMutableString *output = [NSMutableString stringWithCapacity:CC_SHA1_DIGEST_LENGTH * 2];
    for (int i = 0; i < CC_SHA1_DIGEST_LENGTH; i++) {
        [output appendFormat:@"%02x", digest[i]];
    }
    return output;
}

@implementation OTLocalMedia

+ (void)initialize
{
    if (self == [OTLocalMedia class]) {
        gDurationCache = [NSMutableDictionary dictionary];
    }
}

+ (BOOL)isAudioFileAtPath:(NSString *)path
{
    if (path.length == 0) {
        return NO;
    }
    static NSSet *extensions = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        extensions = [NSSet setWithArray:@[
            @"m4a", @"mp3", @"aac", @"wav", @"flac", @"aiff", @"aif",
            @"ogg", @"opus", @"mp4", @"m4b", @"m4r", @"caf", @"alac"
        ]];
    });
    NSString *ext = [[path pathExtension] lowercaseString];
    return [extensions containsObject:ext];
}

+ (BOOL)isHiddenRelativePath:(NSString *)relativePath
{
    for (NSString *component in [relativePath componentsSeparatedByString:@"/"]) {
        if ([component hasPrefix:@"."]) {
            return YES;
        }
    }
    return NO;
}

+ (NSArray<NSString *> *)audioFilesInDirectory:(NSString *)directory
                                     recursive:(BOOL)recursive
                                         limit:(NSUInteger)limit
{
    if (directory.length == 0) {
        return @[];
    }
    NSFileManager *fm = [NSFileManager defaultManager];
    BOOL isDir = NO;
    if (![fm fileExistsAtPath:directory isDirectory:&isDir] || !isDir) {
        return @[];
    }
    if (limit == 0) {
        limit = 2000;
    }
    NSMutableArray<NSString *> *result = [NSMutableArray array];
    if (!recursive) {
        NSArray *contents = [fm contentsOfDirectoryAtPath:directory error:NULL] ?: @[];
        for (NSString *name in contents) {
            if ([name hasPrefix:@"."]) {
                continue;
            }
            NSString *full = [directory stringByAppendingPathComponent:name];
            if ([self isAudioFileAtPath:full]) {
                [result addObject:full];
            }
        }
    } else {
        NSDirectoryEnumerator *enumerator = [fm enumeratorAtPath:directory];
        for (NSString *relative in enumerator) {
            if ([self isHiddenRelativePath:relative]) {
                [enumerator skipDescendants];
                continue;
            }
            if (![self isAudioFileAtPath:relative]) {
                continue;
            }
            NSString *full = [directory stringByAppendingPathComponent:relative];
            [result addObject:full];
            if (result.count >= limit) {
                break;
            }
        }
    }
    [result sortUsingComparator:^NSComparisonResult(NSString *a, NSString *b) {
        return [[a lastPathComponent] localizedCaseInsensitiveCompare:[b lastPathComponent]];
    }];
    return result;
}

+ (NSUInteger)countAudioFilesInDirectory:(NSString *)directory
                                 maxSize:(unsigned long long *)outSize
{
    if (directory.length == 0) {
        if (outSize) *outSize = 0;
        return 0;
    }
    NSFileManager *fm = [NSFileManager defaultManager];
    BOOL isDir = NO;
    if (![fm fileExistsAtPath:directory isDirectory:&isDir] || !isDir) {
        if (outSize) *outSize = 0;
        return 0;
    }
    NSUInteger count = 0;
    unsigned long long total = 0;
    NSUInteger visited = 0;
    NSDirectoryEnumerator *enumerator = [fm enumeratorAtPath:directory];
    for (NSString *relative in enumerator) {
        if (++visited > 3000) {
            break;
        }
        if ([self isHiddenRelativePath:relative]) {
            [enumerator skipDescendants];
            continue;
        }
        if (![self isAudioFileAtPath:relative]) {
            continue;
        }
        NSString *full = [directory stringByAppendingPathComponent:relative];
        NSDictionary *attrs = [fm attributesOfItemAtPath:full error:NULL];
        count++;
        total += attrs.fileSize;
    }
    if (outSize) {
        *outSize = total;
    }
    return count;
}

+ (NSString *)stringFromMetadataItem:(AVMetadataItem *)meta
{
    if (!meta) {
        return nil;
    }
    id value = meta.value;
    if ([value isKindOfClass:[NSString class]]) {
        return [(NSString *)value stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    }
    NSString *string = [meta stringValue];
    if (string.length > 0) {
        return [string stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    }
    return nil;
}

+ (NSData *)artworkDataFromMetadataItem:(AVMetadataItem *)meta
{
    id value = meta.value;
    if ([value isKindOfClass:[NSData class]]) {
        return value;
    }
    if ([value isKindOfClass:[NSDictionary class]]) {
        id data = ((NSDictionary *)value)[@"data"];
        if ([data isKindOfClass:[NSData class]]) {
            return data;
        }
    }
    return nil;
}

+ (NSString *)saveArtworkData:(NSData *)data forPath:(NSString *)path
{
    if (data.length == 0) {
        return nil;
    }
    NSArray *paths = NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES);
    NSString *caches = paths.count > 0 ? paths[0] : NSTemporaryDirectory();
    NSString *directory = [caches stringByAppendingPathComponent:@"PortadasLocales"];
    [[NSFileManager defaultManager] createDirectoryAtPath:directory
                              withIntermediateDirectories:YES
                                               attributes:nil
                                                    error:NULL];
    NSDictionary *attrs = [[NSFileManager defaultManager] attributesOfItemAtPath:path error:NULL];
    NSString *name = [NSString stringWithFormat:@"%@-%llu.img",
                      OTLocalSHA1(path), attrs.fileSize];
    NSString *artPath = [directory stringByAppendingPathComponent:name];
    if (![[NSFileManager defaultManager] fileExistsAtPath:artPath]) {
        if (![data writeToFile:artPath atomically:YES]) {
            return nil;
        }
    }
    return [[NSURL fileURLWithPath:artPath] absoluteString];
}

+ (NSString *)lookupArtworkPathForPath:(NSString *)path
{
    if (path.length == 0) {
        return nil;
    }
    NSArray *paths = NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES);
    NSString *caches = paths.count > 0 ? paths[0] : NSTemporaryDirectory();
    NSString *directory = [caches stringByAppendingPathComponent:@"PortadasLocales"];
    NSString *name = [NSString stringWithFormat:@"%@-lookup.img", OTLocalSHA1(path)];
    return [directory stringByAppendingPathComponent:name];
}

+ (NSString *)saveLookupArtworkData:(NSData *)data forPath:(NSString *)path
{
    if (data.length == 0 || path.length == 0) {
        return nil;
    }
    NSArray *paths = NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES);
    NSString *caches = paths.count > 0 ? paths[0] : NSTemporaryDirectory();
    NSString *directory = [caches stringByAppendingPathComponent:@"PortadasLocales"];
    [[NSFileManager defaultManager] createDirectoryAtPath:directory
                              withIntermediateDirectories:YES
                                               attributes:nil
                                                    error:NULL];
    NSString *artPath = [self lookupArtworkPathForPath:path];
    if (!artPath || ![data writeToFile:artPath atomically:YES]) {
        return nil;
    }
    return [[NSURL fileURLWithPath:artPath] absoluteString];
}

+ (OTItem *)itemForPath:(NSString *)path
{
    if (path.length == 0) {
        return nil;
    }
    NSString *fullPath = [path stringByStandardizingPath];
    if (![[NSFileManager defaultManager] fileExistsAtPath:fullPath]) {
        return nil;
    }

    AVURLAsset *asset = [AVURLAsset URLAssetWithURL:[NSURL fileURLWithPath:fullPath] options:nil];
    double seconds = 0;
    CMTime duration = asset.duration;
    if (CMTIME_IS_VALID(duration)) {
        seconds = CMTimeGetSeconds(duration);
        if (!isfinite(seconds) || seconds < 0) {
            seconds = 0;
        }
    }

    NSString *title = nil;
    NSString *artist = nil;
    NSString *album = nil;
    NSData *artwork = nil;
    for (AVMetadataItem *meta in asset.commonMetadata) {
        NSString *key = meta.commonKey;
        if ([key isEqualToString:AVMetadataCommonKeyTitle]) {
            title = [self stringFromMetadataItem:meta];
        } else if ([key isEqualToString:AVMetadataCommonKeyArtist] ||
                   [key isEqualToString:AVMetadataCommonKeyCreator]) {
            artist = [self stringFromMetadataItem:meta];
        } else if ([key isEqualToString:AVMetadataCommonKeyAlbumName]) {
            album = [self stringFromMetadataItem:meta];
        } else if ([key isEqualToString:AVMetadataCommonKeyArtwork]) {
            artwork = [self artworkDataFromMetadataItem:meta];
        }
    }

    NSString *stem = [[fullPath lastPathComponent] stringByDeletingPathExtension];
    if (title.length == 0) {
        title = stem.length > 0 ? stem : @"Audio local";
    }
    NSString *displayArtist = artist.length > 0 ? artist : @"Archivo local";

    OTItem *item = [[OTItem alloc] init];
    item.itemId = [@"local:" stringByAppendingString:fullPath];
    item.localPath = fullPath;
    item.title = title;
    item.artistsText = displayArtist;
    item.subtitle = displayArtist;
    item.albumText = album ?: @"";
    item.type = OTItemTypeSong;
    item.isDownloaded = YES;
    item.duration = (NSInteger)llround(seconds);
    item.durationText = seconds > 0 ? [self formattedClock:seconds] : @"";
    item.thumbnailURL = [self saveArtworkData:artwork forPath:fullPath];
    if (item.thumbnailURL.length == 0) {
        NSString *lookupPath = [self lookupArtworkPathForPath:fullPath];
        if (lookupPath.length > 0 && [[NSFileManager defaultManager] fileExistsAtPath:lookupPath]) {
            item.thumbnailURL = [[NSURL fileURLWithPath:lookupPath] absoluteString];
        }
    }
    return item;
}

+ (void)loadItemsForPaths:(NSArray<NSString *> *)paths
               completion:(void (^)(NSArray<OTItem *> *items))completion
{
    NSArray *copy = [paths copy] ?: @[];
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NSMutableArray<OTItem *> *items = [NSMutableArray array];
        for (NSString *path in copy) {
            OTItem *item = [self itemForPath:path];
            if (item) {
                [items addObject:item];
            }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            if (completion) {
                completion(items);
            }
        });
    });
}

+ (void)durationForPath:(NSString *)path
             completion:(void (^)(double duration))completion
{
    if (path.length == 0) {
        if (completion) completion(0);
        return;
    }
    @synchronized(gDurationCache) {
        NSNumber *cached = gDurationCache[path];
        if (cached) {
            if (completion) completion(cached.doubleValue);
            return;
        }
    }
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        AVURLAsset *asset = [AVURLAsset URLAssetWithURL:[NSURL fileURLWithPath:path] options:nil];
        double seconds = 0;
        CMTime duration = asset.duration;
        if (CMTIME_IS_VALID(duration)) {
            seconds = CMTimeGetSeconds(duration);
            if (!isfinite(seconds) || seconds < 0) {
                seconds = 0;
            }
        }
        @synchronized(gDurationCache) {
            gDurationCache[path] = @(seconds);
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            if (completion) {
                completion(seconds);
            }
        });
    });
}

+ (NSString *)formattedClock:(double)seconds
{
    if (seconds <= 0 || !isfinite(seconds)) {
        return @"";
    }
    NSInteger total = (NSInteger)llround(seconds);
    NSInteger minutes = total / 60;
    NSInteger secs = total % 60;
    if (minutes >= 60) {
        NSInteger hours = minutes / 60;
        minutes = minutes % 60;
        return [NSString stringWithFormat:@"%ld:%02ld:%02ld", (long)hours, (long)minutes, (long)secs];
    }
    return [NSString stringWithFormat:@"%ld:%02ld", (long)minutes, (long)secs];
}

+ (NSString *)formattedTotalDuration:(double)seconds
{
    if (seconds <= 0 || !isfinite(seconds)) {
        return @"";
    }
    NSInteger total = (NSInteger)llround(seconds);
    NSInteger hours = total / 3600;
    NSInteger minutes = (total % 3600) / 60;
    if (hours > 0) {
        return [NSString stringWithFormat:@"%ld h %ld min", (long)hours, (long)minutes];
    }
    if (minutes > 0) {
        return [NSString stringWithFormat:@"%ld min", (long)minutes];
    }
    return [NSString stringWithFormat:@"%ld s", (long)total];
}

@end
