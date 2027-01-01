//
//  OTLocalMedia.h
//  OpenTune 9
//
//  Utilidades para explorar el disco del iPad (con jailbreak) y convertir
//  archivos de audio locales en OTItem para las listas de reproduccion.
//

#import <Foundation/Foundation.h>
#import "OTItem.h"

@interface OTLocalMedia : NSObject

+ (BOOL)isAudioFileAtPath:(NSString *)path;
+ (NSArray<NSString *> *)audioFilesInDirectory:(NSString *)directory
                                     recursive:(BOOL)recursive
                                         limit:(NSUInteger)limit;
+ (NSUInteger)countAudioFilesInDirectory:(NSString *)directory
                                 maxSize:(unsigned long long *)outSize;
+ (OTItem *)itemForPath:(NSString *)path;
+ (NSString *)lookupArtworkPathForPath:(NSString *)path;
+ (NSString *)saveLookupArtworkData:(NSData *)data forPath:(NSString *)path;
+ (void)loadItemsForPaths:(NSArray<NSString *> *)paths
               completion:(void (^)(NSArray<OTItem *> *items))completion;
+ (void)durationForPath:(NSString *)path
             completion:(void (^)(double duration))completion;
+ (NSString *)formattedClock:(double)seconds;
+ (NSString *)formattedTotalDuration:(double)seconds;

@end
