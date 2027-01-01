//
//  OTArtworkLookup.m
//  OpenTune 9
//

#import "OTArtworkLookup.h"
#import "OTLocalMedia.h"
#import "OTStore.h"
#import <AVFoundation/AVFoundation.h>
#import <math.h>

static NSString *const OTLookupUserAgent =
    @"Mozilla/5.0 (iPad; CPU OS 9_3 like Mac OS X) AppleWebKit/601.1.46 (KHTML, like Gecko) Version/9.0 Mobile/13E233 Safari/601.1";

static NSString *OTTrimString(NSString *string)
{
    if (![string isKindOfClass:[NSString class]]) {
        return @"";
    }
    return [string stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
}

static NSString *OTNormalizeString(NSString *string)
{
    if (string.length == 0) {
        return @"";
    }
    NSString *folded = [string stringByFoldingWithOptions:NSDiacriticInsensitiveSearch
                                                   locale:[NSLocale localeWithLocaleIdentifier:@"en_US"]];
    folded = [folded lowercaseString];
    NSMutableString *result = [NSMutableString stringWithCapacity:folded.length];
    BOOL lastSpace = YES;
    for (NSUInteger i = 0; i < folded.length; i++) {
        unichar c = [folded characterAtIndex:i];
        BOOL alnum = (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9');
        if (alnum) {
            [result appendFormat:@"%C", c];
            lastSpace = NO;
        } else if (!lastSpace) {
            [result appendString:@" "];
            lastSpace = YES;
        }
    }
    return [result stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
}

static NSString *OTCleanTitleString(NSString *string)
{
    NSString *trimmed = OTTrimString(string);
    if (trimmed.length == 0) {
        return @"";
    }
    NSArray *markers = @[@"official", @"oficial", @"video", @"audio", @"lyric", @"letra",
                         @"visualizer", @"visualiser", @"remaster", @"hd", @"4k", @"mv",
                         @"en vivo", @"live", @"full album", @"slowed", @"reverb", @"cover"];
    NSRegularExpression *brackets = [NSRegularExpression regularExpressionWithPattern:@"[\\(\\[][^\\)\\]]*[\\)\\]]"
                                                                              options:0 error:NULL];
    NSMutableString *clean = [trimmed mutableCopy];
    NSArray *matches = [brackets matchesInString:trimmed options:0 range:NSMakeRange(0, trimmed.length)];
    for (NSInteger i = (NSInteger)matches.count - 1; i >= 0; i--) {
        NSTextCheckingResult *match = matches[i];
        NSString *piece = [[trimmed substringWithRange:match.range] lowercaseString];
        BOOL drop = NO;
        for (NSString *marker in markers) {
            if ([piece rangeOfString:marker].location != NSNotFound) {
                drop = YES;
                break;
            }
        }
        if (drop) {
            [clean deleteCharactersInRange:match.range];
        }
    }
    NSArray *dashParts = [clean componentsSeparatedByString:@" - "];
    if (dashParts.count > 1) {
        NSString *suffix = [[dashParts lastObject] lowercaseString];
        for (NSString *marker in markers) {
            if ([suffix rangeOfString:marker].location != NSNotFound) {
                clean = [[dashParts subarrayWithRange:NSMakeRange(0, dashParts.count - 1)]
                         componentsJoinedByString:@" - "].mutableCopy;
                break;
            }
        }
    }
    NSArray *pipeParts = [clean componentsSeparatedByString:@" | "];
    if (pipeParts.count > 1) {
        clean = [pipeParts[0] mutableCopy];
    }
    return OTTrimString(clean);
}

static NSInteger OTLevenshteinDistance(const unichar *a, NSInteger alen, const unichar *b, NSInteger blen)
{
    if (alen == 0) return blen;
    if (blen == 0) return alen;
    NSMutableArray<NSNumber *> *previous = [NSMutableArray arrayWithCapacity:blen + 1];
    for (NSInteger j = 0; j <= blen; j++) {
        [previous addObject:@(j)];
    }
    for (NSInteger i = 1; i <= alen; i++) {
        NSMutableArray<NSNumber *> *current = [NSMutableArray arrayWithCapacity:blen + 1];
        [current addObject:@(i)];
        unichar ca = a[i - 1];
        for (NSInteger j = 1; j <= blen; j++) {
            NSInteger cost = (ca == b[j - 1]) ? 0 : 1;
            NSInteger deletion = [previous[j] integerValue] + 1;
            NSInteger insertion = [current[j - 1] integerValue] + 1;
            NSInteger substitution = [previous[j - 1] integerValue] + cost;
            NSInteger best = MIN(deletion, MIN(insertion, substitution));
            [current addObject:@(best)];
        }
        previous = current;
    }
    return [previous[blen] integerValue];
}

static double OTSimilarity(NSString *left, NSString *right)
{
    NSString *a = OTNormalizeString(left);
    NSString *b = OTNormalizeString(right);
    if (a.length == 0 || b.length == 0) {
        return 0.0;
    }
    if ([a isEqualToString:b]) {
        return 1.0;
    }
    if ((a.length >= 4 && [a rangeOfString:b].location != NSNotFound) ||
        (b.length >= 4 && [b rangeOfString:a].location != NSNotFound)) {
        double ratio = (double)MIN(a.length, b.length) / (double)MAX(a.length, b.length);
        return MIN(0.96, 0.78 + 0.18 * ratio);
    }
    NSInteger alen = (NSInteger)a.length;
    NSInteger blen = (NSInteger)b.length;
    unichar *abuf = malloc(sizeof(unichar) * (NSUInteger)alen);
    unichar *bbuf = malloc(sizeof(unichar) * (NSUInteger)blen);
    if (!abuf || !bbuf) {
        free(abuf);
        free(bbuf);
        return 0.0;
    }
    [a getCharacters:abuf range:NSMakeRange(0, (NSUInteger)alen)];
    [b getCharacters:bbuf range:NSMakeRange(0, (NSUInteger)blen)];
    NSInteger distance = OTLevenshteinDistance(abuf, alen, bbuf, blen);
    free(abuf);
    free(bbuf);
    return MAX(0.0, 1.0 - (double)distance / (double)MAX(alen, blen));
}

static NSMutableSet *gActiveArtworkLookups = nil;

static NSString *OTEncodedQueryComponent(NSString *string)
{
    NSCharacterSet *allowed = [NSCharacterSet characterSetWithCharactersInString:
                               @"abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~"];
    return [string stringByAddingPercentEncodingWithAllowedCharacters:allowed] ?: @"";
}

@interface OTArtworkLookup ()
@property (nonatomic, strong) NSURLSession *session;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *artist;
@property (nonatomic, assign) double duration;
@property (nonatomic, copy) NSString *localPath;
@property (nonatomic, copy) NSString *countryCode;
@property (nonatomic, strong) NSError *lastError;
@property (nonatomic, assign) BOOL didTryFallbackCountry;
@end

@implementation OTArtworkLookup

+ (void)initialize
{
    if (self == [OTArtworkLookup class]) {
        gActiveArtworkLookups = [NSMutableSet set];
    }
}

+ (void)lookupArtworkForItem:(OTItem *)item
                  completion:(void (^)(NSString *, NSString *, NSString *, NSError *))completion
{
    if (!item) {
        if (completion) {
            completion(nil, nil, nil, [NSError errorWithDomain:@"OTArtworkLookup" code:-1
                                                      userInfo:@{NSLocalizedDescriptionKey: @"Canción no válida"}]);
        }
        return;
    }
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        OTArtworkLookup *lookup = [[OTArtworkLookup alloc] init];
        lookup.localPath = item.localPath;
        lookup.duration = (double)item.duration;
        lookup.countryCode = [[NSLocale currentLocale] objectForKey:NSLocaleCountryCode] ?: @"ES";

        NSString *stem = [[item.localPath lastPathComponent] stringByDeletingPathExtension];
        NSString *title = OTTrimString(item.title);
        NSString *artist = OTTrimString(item.artistsText);
        if ([artist caseInsensitiveCompare:@"Archivo local"] == NSOrderedSame) {
            artist = @"";
        }
        if ([title caseInsensitiveCompare:stem] == NSOrderedSame) {
            title = @"";
        }

        if (item.localPath.length > 0 && [[NSFileManager defaultManager] fileExistsAtPath:item.localPath]) {
            AVURLAsset *asset = [AVURLAsset URLAssetWithURL:[NSURL fileURLWithPath:item.localPath] options:nil];
            for (AVMetadataItem *meta in asset.commonMetadata) {
                NSString *key = meta.commonKey;
                id value = meta.value;
                NSString *text = nil;
                if ([value isKindOfClass:[NSString class]]) {
                    text = OTTrimString((NSString *)value);
                } else {
                    text = OTTrimString([meta stringValue]);
                }
                if (text.length == 0) {
                    continue;
                }
                if ([key isEqualToString:AVMetadataCommonKeyTitle] && title.length == 0) {
                    title = text;
                } else if (([key isEqualToString:AVMetadataCommonKeyArtist] ||
                            [key isEqualToString:AVMetadataCommonKeyCreator]) && artist.length == 0) {
                    artist = text;
                }
            }
        }

        // Limpia el nombre del archivo: quita numeros de pista y separa "Artista - Titulo".
        NSString *cleanStem = [stem stringByReplacingOccurrencesOfString:@"_" withString:@" "];
        NSRegularExpression *trackNumber = [NSRegularExpression regularExpressionWithPattern:@"^\\s*\\d{1,3}\\s*[\\.\\-\\)]\\s*"
                                                                                     options:0 error:NULL];
        cleanStem = [trackNumber stringByReplacingMatchesInString:cleanStem options:0
                                                            range:NSMakeRange(0, cleanStem.length)
                                                     withTemplate:@""];
        cleanStem = OTTrimString(cleanStem);

        NSArray *parts = [cleanStem componentsSeparatedByString:@" - "];
        if (parts.count < 2) {
            parts = [cleanStem componentsSeparatedByString:@" – "];
        }
        if (parts.count < 2) {
            parts = [cleanStem componentsSeparatedByString:@" — "];
        }
        NSString *fileArtist = parts.count >= 2 ? OTTrimString(parts[0]) : @"";
        NSString *fileTitle = parts.count >= 2
            ? OTTrimString([[parts subarrayWithRange:NSMakeRange(1, parts.count - 1)] componentsJoinedByString:@" - "])
            : cleanStem;

        if (title.length == 0) {
            title = fileTitle;
            if (artist.length == 0 && fileArtist.length > 0) {
                artist = fileArtist;
            }
        } else if (artist.length == 0 && fileArtist.length > 0) {
            // Si el archivo ya venia como "Artista - Titulo" y los metadatos
            // solo traen el titulo, el primer trozo es el artista.
            if (OTNormalizeString(title).length == 0 ||
                [OTNormalizeString(parts.lastObject) rangeOfString:OTNormalizeString(title)].location != NSNotFound) {
                artist = fileArtist;
            }
        }

        // Si el propio titulo incluye "Artista - Titulo", separalo.
        if (artist.length == 0) {
            NSArray *titleParts = [title componentsSeparatedByString:@" - "];
            if (titleParts.count == 2) {
                NSString *maybeArtist = OTTrimString(titleParts[0]);
                NSString *maybeTitle = OTTrimString(titleParts[1]);
                if (maybeArtist.length > 0 && maybeTitle.length > 0 &&
                    maybeArtist.length <= 40) {
                    artist = maybeArtist;
                    title = maybeTitle;
                }
            }
        }

        lookup.title = OTTrimString(title);
        lookup.artist = OTTrimString(artist);
        if (lookup.title.length == 0 && lookup.artist.length > 0) {
            lookup.title = lookup.artist;
            lookup.artist = @"";
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            // Mantener la busqueda viva hasta que termine: la sesion usa bloques
            // con referencia debil y, sin esta retencion, se perderia la respuesta.
            @synchronized(gActiveArtworkLookups) {
                [gActiveArtworkLookups addObject:lookup];
            }
            [lookup beginLookupWithCompletion:^(NSString *artworkURLString,
                                                NSString *matchedTitle,
                                                NSString *matchedArtist,
                                                NSError *error) {
                @synchronized(gActiveArtworkLookups) {
                    [gActiveArtworkLookups removeObject:lookup];
                }
                if (completion) {
                    completion(artworkURLString, matchedTitle, matchedArtist, error);
                }
            }];
        });
    });
}

- (instancetype)init
{
    self = [super init];
    if (self) {
        NSURLSessionConfiguration *config = [NSURLSessionConfiguration ephemeralSessionConfiguration];
        config.timeoutIntervalForRequest = 15.0;
        config.timeoutIntervalForResource = 25.0;
        config.HTTPAdditionalHeaders = @{@"User-Agent": OTLookupUserAgent};
        _session = [NSURLSession sessionWithConfiguration:config];
    }
    return self;
}

- (void)beginLookupWithCompletion:(void (^)(NSString *, NSString *, NSString *, NSError *))completion
{
    if (self.title.length == 0) {
        if (completion) {
            completion(nil, nil, nil, [NSError errorWithDomain:@"OTArtworkLookup" code:-2
                                                      userInfo:@{NSLocalizedDescriptionKey: @"Sin título reconocible"}]);
        }
        return;
    }
    NSString *query = self.artist.length > 0
        ? [NSString stringWithFormat:@"%@ %@", self.artist, self.title]
        : self.title;
    [self searchQuery:query completion:completion];
}

- (void)searchQuery:(NSString *)query completion:(void (^)(NSString *, NSString *, NSString *, NSError *))completion
{
    NSString *country = self.countryCode.length > 0 ? self.countryCode : @"ES";
    NSString *urlString = [NSString stringWithFormat:
                           @"https://itunes.apple.com/search?term=%@&entity=song&limit=8&country=%@",
                           OTEncodedQueryComponent(query), OTEncodedQueryComponent(country)];
    NSURL *url = [NSURL URLWithString:urlString];
    if (!url) {
        completion(nil, nil, nil, [NSError errorWithDomain:@"OTArtworkLookup" code:-3
                                                  userInfo:@{NSLocalizedDescriptionKey: @"Consulta no válida"}]);
        return;
    }
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url];
    request.timeoutInterval = 15.0;
    __weak typeof(self) weakSelf = self;
    NSURLSessionDataTask *task = [self.session dataTaskWithRequest:request
                                                completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) {
            return;
        }
        NSArray *results = nil;
        if (data.length > 0) {
            id json = [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL];
            if ([json isKindOfClass:[NSDictionary class]]) {
                id raw = ((NSDictionary *)json)[@"results"];
                if ([raw isKindOfClass:[NSArray class]]) {
                    results = raw;
                }
            }
        }
        NSDictionary *best = [strongSelf bestMatchInResults:results
                                                       score:NULL];
        if (!best) {
            if (!strongSelf.didTryFallbackCountry && ![country isEqualToString:@"US"] &&
                strongSelf.artist.length == 0) {
                // Algunos catálogos regionales no tienen el tema: prueba US una vez.
                strongSelf.didTryFallbackCountry = YES;
                strongSelf.countryCode = @"US";
                dispatch_async(dispatch_get_main_queue(), ^{
                    [strongSelf searchQuery:query completion:completion];
                });
                return;
            }
            // Si la primera consulta incluia artista, prueba solo con el titulo.
            if (strongSelf.artist.length > 0 && [query rangeOfString:strongSelf.title].location != NSNotFound &&
                ![query isEqualToString:strongSelf.title]) {
                strongSelf.artist = @"";
                dispatch_async(dispatch_get_main_queue(), ^{
                    [strongSelf searchQuery:strongSelf.title completion:completion];
                });
                return;
            }
            NSError *finalError = error ?: [NSError errorWithDomain:@"OTArtworkLookup" code:-4
                                                           userInfo:@{NSLocalizedDescriptionKey: @"No se encontró la canción"}];
            completion(nil, nil, nil, finalError);
            return;
        }
        NSString *artwork = OTTrimString(best[@"artworkUrl600"]);
        if (artwork.length == 0) {
            artwork = OTTrimString(best[@"artworkUrl100"]);
        }
        if (artwork.length == 0) {
            artwork = OTTrimString(best[@"artworkUrl60"]);
        }
        artwork = [artwork stringByReplacingOccurrencesOfString:@"100x100" withString:@"600x600"];
        artwork = [artwork stringByReplacingOccurrencesOfString:@"60x60" withString:@"600x600"];
        NSString *matchedTitle = OTTrimString(best[@"trackName"]);
        NSString *matchedArtist = OTTrimString(best[@"artistName"]);
        if (artwork.length == 0) {
            completion(nil, matchedTitle, matchedArtist,
                       [NSError errorWithDomain:@"OTArtworkLookup" code:-5
                                       userInfo:@{NSLocalizedDescriptionKey: @"El resultado no tiene portada"}]);
            return;
        }
        [strongSelf downloadArtwork:artwork
                       matchedTitle:matchedTitle
                      matchedArtist:matchedArtist
                         completion:completion];
    }];
    [task resume];
}

- (NSDictionary *)bestMatchInResults:(NSArray *)results score:(double *)outScore
{
    NSDictionary *best = nil;
    double bestScore = -1.0;
    NSString *needleTitle = OTCleanTitleString(self.title);
    NSString *needleRawTitle = self.title;
    for (id object in results ?: @[]) {
        if (![object isKindOfClass:[NSDictionary class]]) {
            continue;
        }
        NSDictionary *item = (NSDictionary *)object;
        NSString *track = OTTrimString(item[@"trackName"]);
        if (track.length == 0) {
            continue;
        }
        NSString *candidateArtist = OTTrimString(item[@"artistName"]);
        double titleScore = OTSimilarity(needleTitle, OTCleanTitleString(track));
        titleScore = MAX(titleScore, OTSimilarity(needleRawTitle, track));
        if (titleScore < 0.56) {
            continue;
        }
        double artistScore = 0.5;
        if (self.artist.length > 0) {
            artistScore = OTSimilarity(self.artist, candidateArtist);
            // Artista dentro de una lista de varios: "A, B & C".
            if (artistScore < 0.75) {
                for (NSString *part in [candidateArtist componentsSeparatedByCharactersInSet:
                                        [NSCharacterSet characterSetWithCharactersInString:@",&/"]]) {
                    artistScore = MAX(artistScore, OTSimilarity(self.artist, part));
                }
            }
        }
        double score = titleScore * 0.68 + artistScore * 0.32;
        double candidateDuration = [item[@"trackTimeMillis"] doubleValue] / 1000.0;
        if (self.duration > 1.0 && candidateDuration > 1.0) {
            double diff = fabs(self.duration - candidateDuration);
            if (diff <= 3.0) {
                score += 0.12;
            } else if (diff <= 8.0) {
                score += 0.05;
            } else if (diff > 25.0) {
                score -= 0.15;
            }
        }
        if (titleScore >= 0.58 && score >= 0.64 && score > bestScore) {
            bestScore = score;
            best = item;
        }
    }
    if (outScore) {
        *outScore = bestScore;
    }
    return best;
}

- (void)downloadArtwork:(NSString *)artworkURLString
           matchedTitle:(NSString *)matchedTitle
          matchedArtist:(NSString *)matchedArtist
             completion:(void (^)(NSString *, NSString *, NSString *, NSError *))completion
{
    NSURL *url = [NSURL URLWithString:artworkURLString];
    if (!url) {
        completion(nil, matchedTitle, matchedArtist,
                   [NSError errorWithDomain:@"OTArtworkLookup" code:-6
                                   userInfo:@{NSLocalizedDescriptionKey: @"Portada no válida"}]);
        return;
    }
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url];
    request.timeoutInterval = 15.0;
    __weak typeof(self) weakSelf = self;
    NSURLSessionDataTask *task = [self.session dataTaskWithRequest:request
                                                completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) {
            return;
        }
        if (error || data.length < 200) {
            completion(nil, matchedTitle, matchedArtist,
                       error ?: [NSError errorWithDomain:@"OTArtworkLookup" code:-7
                                                userInfo:@{NSLocalizedDescriptionKey: @"No se pudo descargar la portada"}]);
            return;
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            NSString *saved = [OTLocalMedia saveLookupArtworkData:data forPath:strongSelf.localPath];
            if (saved.length == 0) {
                completion(nil, matchedTitle, matchedArtist,
                           [NSError errorWithDomain:@"OTArtworkLookup" code:-8
                                           userInfo:@{NSLocalizedDescriptionKey: @"No se pudo guardar la portada"}]);
            } else {
                completion(saved, matchedTitle, matchedArtist, nil);
            }
        });
    }];
    [task resume];
}

@end
