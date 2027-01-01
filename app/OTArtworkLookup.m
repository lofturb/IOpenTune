//
//  OTArtworkLookup.m
//  OpenTune 9
//

#import "OTArtworkLookup.h"
#import "OTLocalMedia.h"
#import "OTStore.h"
#import "OTInnertube.h"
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

typedef void (^OTArtworkLookupCompletion)(NSString *, NSString *, NSString *, NSError *);

@interface OTArtworkLookup ()
@property (nonatomic, strong) NSURLSession *session;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *artist;
@property (nonatomic, copy) NSString *album;
@property (nonatomic, assign) double duration;
@property (nonatomic, copy) NSString *localPath;
@property (nonatomic, copy) NSString *countryCode;
@property (nonatomic, strong) NSError *lastError;
@property (nonatomic, assign) BOOL didTryFallbackCountry;
@property (nonatomic, copy) NSString *originalArtist;
@property (nonatomic, copy) void (^finalCompletion)(NSString *, NSString *, NSString *, NSError *);
@property (nonatomic, assign) BOOL finished;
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
        NSString *album = OTTrimString(item.albumText);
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
                } else if ([key isEqualToString:AVMetadataCommonKeyAlbumName] && album.length == 0) {
                    album = text;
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
        lookup.album = OTTrimString(album);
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
    self.finalCompletion = completion;
    self.originalArtist = self.artist;
    self.finished = NO;
    if (self.title.length == 0) {
        [self finishLookupWithError:[NSError errorWithDomain:@"OTArtworkLookup" code:-2
                                                  userInfo:@{NSLocalizedDescriptionKey: @"Sin título reconocible"}]];
        return;
    }
    [self searchITunesTrack];
}

- (void)rememberError:(NSError *)error
{
    if (error) {
        self.lastError = error;
    }
}

- (void)finishLookupWithError:(NSError *)error
{
    if (self.finished) {
        return;
    }
    self.finished = YES;
    NSError *finalError = error ?: self.lastError ?:
        [NSError errorWithDomain:@"OTArtworkLookup" code:-4
                       userInfo:@{NSLocalizedDescriptionKey: @"No se encontró la canción"}];
    self.lastError = finalError;
    OTArtworkLookupCompletion done = self.finalCompletion;
    self.finalCompletion = nil;
    if (done) {
        done(nil, nil, nil, finalError);
    }
}

- (NSString *)primaryQuery
{
    NSString *artist = self.originalArtist.length > 0 ? self.originalArtist : self.artist;
    if (artist.length > 0) {
        return [NSString stringWithFormat:@"%@ %@", artist, self.title];
    }
    return self.title;
}

- (double)titleScoreForCandidate:(NSString *)candidateTitle
{
    NSString *track = OTTrimString(candidateTitle);
    if (track.length == 0) {
        return 0.0;
    }
    double score = OTSimilarity(OTCleanTitleString(self.title), OTCleanTitleString(track));
    score = MAX(score, OTSimilarity(self.title, track));
    return score;
}

- (double)scoreForTitle:(NSString *)candidateTitle
                 artist:(NSString *)candidateArtist
                  album:(NSString *)candidateAlbum
               duration:(double)candidateDuration
{
    double titleScore = [self titleScoreForCandidate:candidateTitle];
    if (titleScore < 0.56) {
        return -1.0;
    }
    NSString *needleArtist = self.originalArtist.length > 0 ? self.originalArtist : self.artist;
    double artistScore = 0.5;
    if (needleArtist.length > 0) {
        artistScore = OTSimilarity(needleArtist, candidateArtist ?: @"");
        if (artistScore < 0.75 && candidateArtist.length > 0) {
            for (NSString *part in [candidateArtist componentsSeparatedByCharactersInSet:
                                    [NSCharacterSet characterSetWithCharactersInString:@",&/"]]) {
                artistScore = MAX(artistScore, OTSimilarity(needleArtist, part));
            }
        }
    }
    double score = titleScore * 0.68 + artistScore * 0.32;
    if (self.album.length > 0 && candidateAlbum.length > 0) {
        double albumScore = OTSimilarity(self.album, candidateAlbum);
        if (albumScore >= 0.75) {
            score += 0.08;
        } else if (albumScore < 0.35) {
            score -= 0.05;
        }
    }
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
    if (titleScore >= 0.58 && score >= 0.64) {
        return score;
    }
    return -1.0;
}

- (double)scoreForAlbumTitle:(NSString *)candidateAlbum artist:(NSString *)candidateArtist
{
    if (self.album.length == 0 || candidateAlbum.length == 0) {
        return -1.0;
    }
    double albumScore = OTSimilarity(self.album, candidateAlbum);
    if (albumScore < 0.68) {
        return -1.0;
    }
    double artistScore = 0.6;
    if (self.originalArtist.length > 0) {
        artistScore = OTSimilarity(self.originalArtist, candidateArtist ?: @"");
        if (artistScore < 0.75 && candidateArtist.length > 0) {
            for (NSString *part in [candidateArtist componentsSeparatedByCharactersInSet:
                                    [NSCharacterSet characterSetWithCharactersInString:@",&/"]]) {
                artistScore = MAX(artistScore, OTSimilarity(self.originalArtist, part));
            }
        }
        if (artistScore < 0.55) {
            return -1.0;
        }
    }
    return albumScore * 0.7 + artistScore * 0.3;
}

- (void)fetchJSONURL:(NSString *)urlString
          completion:(void (^)(id json, NSError *error))completion
{
    NSURL *url = [NSURL URLWithString:urlString];
    if (!url) {
        completion(nil, [NSError errorWithDomain:@"OTArtworkLookup" code:-3
                                        userInfo:@{NSLocalizedDescriptionKey: @"Consulta no válida"}]);
        return;
    }
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url];
    request.timeoutInterval = 15.0;
    request.HTTPMethod = @"GET";
    NSURLSessionDataTask *task = [self.session dataTaskWithRequest:request
                                                completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        if (error) {
            completion(nil, error);
            return;
        }
        if (data.length == 0) {
            completion(nil, [NSError errorWithDomain:@"OTArtworkLookup" code:-4
                                            userInfo:@{NSLocalizedDescriptionKey: @"Respuesta vacía"}]);
            return;
        }
        id json = [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL];
        if (!json) {
            completion(nil, [NSError errorWithDomain:@"OTArtworkLookup" code:-4
                                            userInfo:@{NSLocalizedDescriptionKey: @"Respuesta no válida"}]);
            return;
        }
        completion(json, nil);
    }];
    [task resume];
}

#pragma mark - iTunes

- (void)searchITunesTrack
{
    [self requestITunesTrackQuery:[self primaryQuery] titleOnly:NO];
}

- (void)requestITunesTrackQuery:(NSString *)query titleOnly:(BOOL)titleOnly
{
    NSString *country = self.countryCode.length > 0 ? self.countryCode : @"ES";
    NSString *urlString = [NSString stringWithFormat:
                           @"https://itunes.apple.com/search?term=%@&entity=song&limit=8&country=%@",
                           OTEncodedQueryComponent(query), OTEncodedQueryComponent(country)];
    __weak typeof(self) weakSelf = self;
    [self fetchJSONURL:urlString completion:^(id json, NSError *error) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) {
            return;
        }
        NSArray *results = nil;
        if ([json isKindOfClass:[NSDictionary class]]) {
            id raw = ((NSDictionary *)json)[@"results"];
            if ([raw isKindOfClass:[NSArray class]]) {
                results = raw;
            }
        }
        NSDictionary *best = [strongSelf bestMatchInResults:results];
        if (best) {
            NSString *artwork = OTTrimString(best[@"artworkUrl600"]);
            if (artwork.length == 0) artwork = OTTrimString(best[@"artworkUrl100"]);
            if (artwork.length == 0) artwork = OTTrimString(best[@"artworkUrl60"]);
            artwork = [artwork stringByReplacingOccurrencesOfString:@"100x100" withString:@"600x600"];
            artwork = [artwork stringByReplacingOccurrencesOfString:@"60x60" withString:@"600x600"];
            if (artwork.length > 0) {
                [strongSelf deliverArtworkURLString:artwork
                                       matchedTitle:OTTrimString(best[@"trackName"])
                                      matchedArtist:OTTrimString(best[@"artistName"])
                                            failure:^{
                    [strongSelf searchITunesAlbum];
                }];
                return;
            }
        }
        [strongSelf rememberError:error];
        if (!strongSelf.didTryFallbackCountry && ![country isEqualToString:@"US"]) {
            strongSelf.didTryFallbackCountry = YES;
            strongSelf.countryCode = @"US";
            [strongSelf requestITunesTrackQuery:query titleOnly:titleOnly];
            return;
        }
        if (!titleOnly && strongSelf.originalArtist.length > 0) {
            [strongSelf requestITunesTrackQuery:strongSelf.title titleOnly:YES];
            return;
        }
        [strongSelf searchITunesAlbum];
    }];
}

- (NSDictionary *)bestMatchInResults:(NSArray *)results
{
    NSDictionary *best = nil;
    double bestScore = -1.0;
    for (id object in results ?: @[]) {
        if (![object isKindOfClass:[NSDictionary class]]) {
            continue;
        }
        NSDictionary *item = (NSDictionary *)object;
        NSString *track = OTTrimString(item[@"trackName"]);
        if (track.length == 0) {
            continue;
        }
        double score = [self scoreForTitle:track
                                    artist:OTTrimString(item[@"artistName"])
                                     album:OTTrimString(item[@"collectionName"])
                                  duration:[item[@"trackTimeMillis"] doubleValue] / 1000.0];
        if (score > bestScore) {
            bestScore = score;
            best = item;
        }
    }
    return best;
}

- (void)searchITunesAlbum
{
    if (self.album.length == 0 || self.originalArtist.length == 0) {
        [self searchDeezerTrack];
        return;
    }
    NSString *country = self.countryCode.length > 0 ? self.countryCode : @"ES";
    NSString *term = [NSString stringWithFormat:@"%@ %@", self.originalArtist, self.album];
    NSString *urlString = [NSString stringWithFormat:
                           @"https://itunes.apple.com/search?term=%@&entity=album&limit=8&country=%@",
                           OTEncodedQueryComponent(term), OTEncodedQueryComponent(country)];
    __weak typeof(self) weakSelf = self;
    [self fetchJSONURL:urlString completion:^(id json, NSError *error) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) return;
        NSArray *results = nil;
        if ([json isKindOfClass:[NSDictionary class]]) {
            id raw = ((NSDictionary *)json)[@"results"];
            if ([raw isKindOfClass:[NSArray class]]) results = raw;
        }
        NSDictionary *best = nil;
        double bestScore = 0.0;
        for (id object in results ?: @[]) {
            if (![object isKindOfClass:[NSDictionary class]]) continue;
            NSDictionary *item = (NSDictionary *)object;
            double score = [strongSelf scoreForAlbumTitle:OTTrimString(item[@"collectionName"])
                                                   artist:OTTrimString(item[@"artistName"])];
            if (score > bestScore) {
                bestScore = score;
                best = item;
            }
        }
        NSString *artwork = nil;
        if (best) {
            artwork = OTTrimString(best[@"artworkUrl100"]);
            if (artwork.length == 0) artwork = OTTrimString(best[@"artworkUrl60"]);
            artwork = [artwork stringByReplacingOccurrencesOfString:@"100x100" withString:@"600x600"];
            artwork = [artwork stringByReplacingOccurrencesOfString:@"60x60" withString:@"600x600"];
        }
        if (artwork.length > 0) {
            [strongSelf deliverArtworkURLString:artwork
                                   matchedTitle:OTTrimString(best[@"collectionName"])
                                  matchedArtist:OTTrimString(best[@"artistName"])
                                        failure:^{
                [strongSelf searchDeezerTrack];
            }];
            return;
        }
        [strongSelf rememberError:error];
        [strongSelf searchDeezerTrack];
    }];
}

#pragma mark - Deezer

- (void)searchDeezerTrack
{
    NSString *urlString = [NSString stringWithFormat:
                           @"https://api.deezer.com/search?q=%@&limit=15",
                           OTEncodedQueryComponent([self primaryQuery])];
    __weak typeof(self) weakSelf = self;
    [self fetchJSONURL:urlString completion:^(id json, NSError *error) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) return;
        NSArray *data = nil;
        if ([json isKindOfClass:[NSDictionary class]]) {
            id raw = ((NSDictionary *)json)[@"data"];
            if ([raw isKindOfClass:[NSArray class]]) data = raw;
        }
        NSDictionary *best = nil;
        NSString *bestArtwork = nil;
        double bestScore = -1.0;
        for (id object in data ?: @[]) {
            if (![object isKindOfClass:[NSDictionary class]]) continue;
            NSDictionary *item = (NSDictionary *)object;
            NSDictionary *artist = [item[@"artist"] isKindOfClass:[NSDictionary class]] ? item[@"artist"] : nil;
            NSDictionary *album = [item[@"album"] isKindOfClass:[NSDictionary class]] ? item[@"album"] : nil;
            NSString *artwork = OTTrimString(album[@"cover_xl"]);
            if (artwork.length == 0) artwork = OTTrimString(album[@"cover_big"]);
            if (artwork.length == 0) artwork = OTTrimString(album[@"cover"]);
            if (artwork.length == 0) continue;
            double score = [strongSelf scoreForTitle:OTTrimString(item[@"title"])
                                              artist:OTTrimString(artist[@"name"])
                                               album:OTTrimString(album[@"title"])
                                            duration:[item[@"duration"] doubleValue]];
            if (score > bestScore) {
                bestScore = score;
                best = item;
                bestArtwork = artwork;
            }
        }
        if (best && bestArtwork.length > 0) {
            NSDictionary *artist = [best[@"artist"] isKindOfClass:[NSDictionary class]] ? best[@"artist"] : nil;
            [strongSelf deliverArtworkURLString:bestArtwork
                                   matchedTitle:OTTrimString(best[@"title"])
                                  matchedArtist:OTTrimString(artist[@"name"])
                                        failure:^{
                [strongSelf searchDeezerAlbum];
            }];
            return;
        }
        [strongSelf rememberError:error];
        [strongSelf searchDeezerAlbum];
    }];
}

- (void)searchDeezerAlbum
{
    if (self.album.length == 0 || self.originalArtist.length == 0) {
        [self searchMusicBrainz];
        return;
    }
    NSString *term = [NSString stringWithFormat:@"%@ %@", self.originalArtist, self.album];
    NSString *urlString = [NSString stringWithFormat:
                           @"https://api.deezer.com/search/album?q=%@&limit=10",
                           OTEncodedQueryComponent(term)];
    __weak typeof(self) weakSelf = self;
    [self fetchJSONURL:urlString completion:^(id json, NSError *error) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) return;
        NSArray *data = nil;
        if ([json isKindOfClass:[NSDictionary class]]) {
            id raw = ((NSDictionary *)json)[@"data"];
            if ([raw isKindOfClass:[NSArray class]]) data = raw;
        }
        NSDictionary *best = nil;
        NSString *bestArtwork = nil;
        double bestScore = -1.0;
        for (id object in data ?: @[]) {
            if (![object isKindOfClass:[NSDictionary class]]) continue;
            NSDictionary *item = (NSDictionary *)object;
            NSDictionary *artist = [item[@"artist"] isKindOfClass:[NSDictionary class]] ? item[@"artist"] : nil;
            NSString *artwork = OTTrimString(item[@"cover_xl"]);
            if (artwork.length == 0) artwork = OTTrimString(item[@"cover_big"]);
            if (artwork.length == 0) artwork = OTTrimString(item[@"cover"]);
            if (artwork.length == 0) continue;
            double score = [strongSelf scoreForAlbumTitle:OTTrimString(item[@"title"])
                                                   artist:OTTrimString(artist[@"name"])];
            if (score > bestScore) {
                bestScore = score;
                best = item;
                bestArtwork = artwork;
            }
        }
        if (best && bestArtwork.length > 0) {
            NSDictionary *artist = [best[@"artist"] isKindOfClass:[NSDictionary class]] ? best[@"artist"] : nil;
            [strongSelf deliverArtworkURLString:bestArtwork
                                   matchedTitle:OTTrimString(best[@"title"])
                                  matchedArtist:OTTrimString(artist[@"name"])
                                        failure:^{
                [strongSelf searchMusicBrainz];
            }];
            return;
        }
        [strongSelf rememberError:error];
        [strongSelf searchMusicBrainz];
    }];
}

#pragma mark - MusicBrainz / Cover Art Archive

static NSString *OTEscapeLucene(NSString *value)
{
    NSString *escaped = [value stringByReplacingOccurrencesOfString:@"\\" withString:@"\\\\"];
    escaped = [escaped stringByReplacingOccurrencesOfString:@"\"" withString:@"\\\""];
    return escaped ?: @"";
}

- (NSString *)artistFromMusicBrainzRecording:(NSDictionary *)recording
{
    NSArray *credits = recording[@"artist-credit"];
    if (![credits isKindOfClass:[NSArray class]]) {
        return @"";
    }
    NSMutableArray<NSString *> *names = [NSMutableArray array];
    for (id object in credits) {
        if (![object isKindOfClass:[NSDictionary class]]) continue;
        NSDictionary *credit = (NSDictionary *)object;
        NSString *name = OTTrimString(credit[@"name"]);
        if (name.length == 0) {
            NSDictionary *artist = [credit[@"artist"] isKindOfClass:[NSDictionary class]] ? credit[@"artist"] : nil;
            name = OTTrimString(artist[@"name"]);
        }
        if (name.length > 0 && ![names containsObject:name]) {
            [names addObject:name];
        }
    }
    return [names componentsJoinedByString:@", "];
}

- (NSString *)releaseIDFromMusicBrainzRecording:(NSDictionary *)recording
{
    NSArray *releases = recording[@"releases"];
    if (![releases isKindOfClass:[NSArray class]]) {
        return @"";
    }
    NSString *fallback = @"";
    double bestScore = -1.0;
    for (id object in releases) {
        if (![object isKindOfClass:[NSDictionary class]]) continue;
        NSDictionary *release = (NSDictionary *)object;
        NSString *releaseID = OTTrimString(release[@"id"]);
        if (releaseID.length == 0) continue;
        if (fallback.length == 0) fallback = releaseID;
        if (self.album.length > 0) {
            double score = OTSimilarity(self.album, OTTrimString(release[@"title"]));
            if (score > bestScore) {
                bestScore = score;
                fallback = releaseID;
            }
        }
    }
    return fallback;
}

- (void)searchMusicBrainz
{
    NSString *title = OTEscapeLucene(self.title);
    NSString *query;
    if (self.originalArtist.length > 0) {
        query = [NSString stringWithFormat:@"recording:\"%@\" AND artist:\"%@\"",
                 title, OTEscapeLucene(self.originalArtist)];
    } else {
        query = [NSString stringWithFormat:@"recording:\"%@\"", title];
    }
    NSString *urlString = [NSString stringWithFormat:
                           @"https://musicbrainz.org/ws/2/recording/?query=%@&fmt=json&limit=6",
                           OTEncodedQueryComponent(query)];
    NSURL *url = [NSURL URLWithString:urlString];
    if (!url) {
        [self searchYouTubeMusic];
        return;
    }
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url];
    request.timeoutInterval = 15.0;
    request.HTTPMethod = @"GET";
    [request setValue:@"OpenTune9/1.5 (https://github.com/lofturb/IOpenTune)" forHTTPHeaderField:@"User-Agent"];
    __weak typeof(self) weakSelf = self;
    NSURLSessionDataTask *task = [self.session dataTaskWithRequest:request
                                                completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) return;
        id json = data.length > 0 ? [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL] : nil;
        NSArray *recordings = nil;
        if ([json isKindOfClass:[NSDictionary class]]) {
            id raw = ((NSDictionary *)json)[@"recordings"];
            if ([raw isKindOfClass:[NSArray class]]) recordings = raw;
        }
        NSString *bestReleaseID = nil;
        NSString *bestTitle = nil;
        NSString *bestArtist = nil;
        double bestScore = 0.0;
        for (id object in recordings ?: @[]) {
            if (![object isKindOfClass:[NSDictionary class]]) continue;
            NSDictionary *recording = (NSDictionary *)object;
            NSString *candidateTitle = OTTrimString(recording[@"title"]);
            NSString *candidateArtist = [strongSelf artistFromMusicBrainzRecording:recording];
            double titleScore = [strongSelf titleScoreForCandidate:candidateTitle];
            double mbScore = [recording[@"score"] doubleValue] / 100.0;
            if (titleScore < 0.62 || (mbScore > 0 && mbScore < 0.6)) continue;
            if (strongSelf.originalArtist.length > 0) {
                double artistScore = OTSimilarity(strongSelf.originalArtist, candidateArtist);
                if (artistScore < 0.5) continue;
            }
            NSString *releaseID = [strongSelf releaseIDFromMusicBrainzRecording:recording];
            if (releaseID.length == 0) continue;
            double score = titleScore * 0.7 + MAX(mbScore, 0.5) * 0.3;
            if (score > bestScore) {
                bestScore = score;
                bestReleaseID = releaseID;
                bestTitle = candidateTitle;
                bestArtist = candidateArtist;
            }
        }
        if (bestReleaseID.length > 0) {
            NSString *artwork = [NSString stringWithFormat:
                                 @"https://coverartarchive.org/release/%@/front-500", bestReleaseID];
            [strongSelf deliverArtworkURLString:artwork
                                   matchedTitle:bestTitle
                                  matchedArtist:bestArtist
                                        failure:^{
                [strongSelf searchYouTubeMusic];
            }];
            return;
        }
        [strongSelf rememberError:error];
        [strongSelf searchYouTubeMusic];
    }];
    [task resume];
}

#pragma mark - YouTube Music

- (void)searchYouTubeMusic
{
    dispatch_async(dispatch_get_main_queue(), ^{
        __weak typeof(self) weakSelf = self;
        [[OTInnertube shared] search:[self primaryQuery]
                              filter:OTSearchFilterSongs
                          completion:^(NSArray<OTSection *> *sections, NSString *continuation, NSError *error) {
            __strong typeof(weakSelf) strongSelf = weakSelf;
            if (!strongSelf) return;
            OTItem *best = nil;
            double bestScore = -1.0;
            for (OTSection *section in sections ?: @[]) {
                for (OTItem *item in section.items ?: @[]) {
                    if (item.itemId.length == 0 || item.thumbnailURL.length == 0) continue;
                    if (item.type != OTItemTypeSong && item.type != OTItemTypeVideo) continue;
                    double score = [strongSelf scoreForTitle:item.title
                                                      artist:item.artistsText
                                                       album:item.albumText
                                                    duration:(double)item.duration];
                    if (score >= 0.68 && score > bestScore) {
                        bestScore = score;
                        best = item;
                    }
                }
            }
            if (best) {
                [strongSelf deliverArtworkURLString:best.thumbnailURL
                                       matchedTitle:best.title
                                      matchedArtist:best.artistsText
                                            failure:^{
                    [strongSelf finishLookupWithError:nil];
                }];
                return;
            }
            [strongSelf rememberError:error];
            [strongSelf finishLookupWithError:error];
        }];
    });
}

#pragma mark - Descarga y guardado

- (BOOL)isImageData:(NSData *)data
{
    if (data.length < 200) {
        return NO;
    }
    const unsigned char *bytes = (const unsigned char *)data.bytes;
    if (bytes[0] == 0xFF && bytes[1] == 0xD8) return YES;       // JPEG
    if (bytes[0] == 0x89 && bytes[1] == 0x50 && bytes[2] == 0x4E) return YES; // PNG
    if (bytes[0] == 'G' && bytes[1] == 'I' && bytes[2] == 'F') return YES;    // GIF
    if (data.length > 12 && bytes[0] == 'R' && bytes[1] == 'I' && bytes[2] == 'F' &&
        bytes[8] == 'W' && bytes[9] == 'E' && bytes[10] == 'B' && bytes[11] == 'P') return YES;
    return NO;
}

- (void)deliverArtworkURLString:(NSString *)artworkURLString
                   matchedTitle:(NSString *)matchedTitle
                  matchedArtist:(NSString *)matchedArtist
                        failure:(void (^)(void))failure
{
    if (self.finished) {
        return;
    }
    NSURL *url = [NSURL URLWithString:artworkURLString ?: @""];
    if (!url || (url.scheme.length > 0 && ![url.scheme.lowercaseString isEqualToString:@"http"] &&
                 ![url.scheme.lowercaseString isEqualToString:@"https"])) {
        [self rememberError:[NSError errorWithDomain:@"OTArtworkLookup" code:-6
                                           userInfo:@{NSLocalizedDescriptionKey: @"Portada no válida"}]];
        if (failure) failure();
        return;
    }
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url];
    request.timeoutInterval = 20.0;
    __weak typeof(self) weakSelf = self;
    NSURLSessionDataTask *task = [self.session dataTaskWithRequest:request
                                                completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) return;
        NSInteger status = [response isKindOfClass:[NSHTTPURLResponse class]]
            ? [(NSHTTPURLResponse *)response statusCode] : 200;
        if (error || status < 200 || status >= 300 || ![strongSelf isImageData:data]) {
            NSError *finalError = error ?: [NSError errorWithDomain:@"OTArtworkLookup" code:-7
                                                         userInfo:@{NSLocalizedDescriptionKey: @"No se pudo descargar la portada"}];
            [strongSelf rememberError:finalError];
            if (failure) {
                failure();
            } else {
                [strongSelf finishLookupWithError:finalError];
            }
            return;
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            if (strongSelf.finished) return;
            NSString *saved = [OTLocalMedia saveLookupArtworkData:data forPath:strongSelf.localPath];
            if (saved.length == 0) {
                NSError *saveError = [NSError errorWithDomain:@"OTArtworkLookup" code:-8
                                                    userInfo:@{NSLocalizedDescriptionKey: @"No se pudo guardar la portada"}];
                [strongSelf rememberError:saveError];
                if (failure) {
                    failure();
                } else {
                    [strongSelf finishLookupWithError:saveError];
                }
                return;
            }
            if (strongSelf.finished) return;
            strongSelf.finished = YES;
            OTArtworkLookupCompletion done = strongSelf.finalCompletion;
            strongSelf.finalCompletion = nil;
            if (done) {
                done(saved, matchedTitle, matchedArtist, nil);
            }
        });
    }];
    [task resume];
}

@end
