//
//  OTArtworkLookup.h
//  OpenTune 9
//
//  Busca portadas para canciones locales usando su titulo, artista y archivo.
//

#import <Foundation/Foundation.h>
#import "OTItem.h"

@interface OTArtworkLookup : NSObject

+ (void)lookupArtworkForItem:(OTItem *)item
                  completion:(void (^)(NSString *artworkURLString,
                                       NSString *matchedTitle,
                                       NSString *matchedArtist,
                                       NSError *error))completion;

@end
