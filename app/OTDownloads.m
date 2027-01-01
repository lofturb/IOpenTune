//
//  OTDownloads.m
//  OpenTune 9
//

#import "OTDownloads.h"
#import "OTInnertube.h"
#import "OTStore.h"

NSString *const OTDownloadsDidChangeNotification = @"OTDownloadsDidChangeNotification";

@interface OTDownloadSegment : NSObject
@property (nonatomic, assign) long long start;
@property (nonatomic, assign) long long end;
@property (nonatomic, assign) long long expected;
@property (nonatomic, assign) long long received;
@property (nonatomic, strong) NSMutableData *data;
@property (nonatomic, strong) NSURLSessionDataTask *task;
@property (nonatomic, assign) NSInteger retries;
@property (nonatomic, assign) BOOL completed;
@end

@implementation OTDownloadSegment
- (instancetype)init
{
    self = [super init];
    if (self) {
        _data = [NSMutableData data];
        _expected = -1;
    }
    return self;
}
@end

@interface OTDownloadJob : NSObject
@property (nonatomic, copy) NSString *itemId;
@property (nonatomic, strong) OTItem *item;
@property (nonatomic, strong) NSURL *url;
@property (nonatomic, copy) NSString *userAgent;
@property (nonatomic, assign) long long totalSize;
@property (nonatomic, assign) NSInteger generation;
@property (nonatomic, assign) NSInteger connectionCount;
@property (nonatomic, strong) NSMutableArray<OTDownloadSegment *> *segments;
@property (nonatomic, assign) long long receivedTotal;
@property (nonatomic, assign) double lastReported;
@property (nonatomic, assign) BOOL probing;
@property (nonatomic, strong) NSURLSessionDataTask *probeTask;
@end

@implementation OTDownloadJob
- (instancetype)init
{
    self = [super init];
    if (self) {
        _segments = [NSMutableArray array];
        _connectionCount = 1;
        _totalSize = -1;
        _lastReported = 0.0;
    }
    return self;
}
@end

@interface OTDownloads () <NSURLSessionDataDelegate>
@property (nonatomic, strong) NSURLSession *session;
@property (nonatomic, strong) NSMutableDictionary<NSString *, OTDownloadJob *> *jobs;
@property (nonatomic, strong) NSMutableDictionary<NSString *, OTDownloadProgress> *progressBlocks;
@property (nonatomic, strong) NSMutableDictionary<NSString *, OTDownloadCompletion> *completionBlocks;
@property (nonatomic, strong) NSMutableDictionary<NSString *, OTItem *> *pendingItems;
@end

@implementation OTDownloads

+ (instancetype)sharedDownloads
{
    static OTDownloads *downloads = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        downloads = [[OTDownloads alloc] init];
    });
    return downloads;
}

- (instancetype)init
{
    self = [super init];
    if (self) {
        _jobs = [NSMutableDictionary dictionary];
        _progressBlocks = [NSMutableDictionary dictionary];
        _completionBlocks = [NSMutableDictionary dictionary];
        _pendingItems = [NSMutableDictionary dictionary];

        NSURLSessionConfiguration *config = [NSURLSessionConfiguration defaultSessionConfiguration];
        config.timeoutIntervalForRequest = 30.0;
        config.timeoutIntervalForResource = 900.0;
        config.HTTPMaximumConnectionsPerHost = 8;
        _session = [NSURLSession sessionWithConfiguration:config delegate:self delegateQueue:[NSOperationQueue mainQueue]];
    }
    return self;
}

- (BOOL)isDownloadingItem:(OTItem *)item
{
    return item.itemId.length > 0 && (self.pendingItems[item.itemId] != nil || self.jobs[item.itemId] != nil);
}

- (void)downloadItem:(OTItem *)item
            progress:(OTDownloadProgress)progress
          completion:(OTDownloadCompletion)completion
{
    if (!item.isPlayable || item.isLocalFile) {
        if (completion) {
            completion(NO, [NSError errorWithDomain:@"OTDownloads" code:-1
                                           userInfo:@{NSLocalizedDescriptionKey: @"Canción no válida"}], nil);
        }
        return;
    }
    if (item.itemId.length == 0) {
        if (completion) {
            completion(NO, [NSError errorWithDomain:@"OTDownloads" code:-1
                                           userInfo:@{NSLocalizedDescriptionKey: @"Canción no válida"}], nil);
        }
        return;
    }
    if (self.pendingItems[item.itemId] || self.jobs[item.itemId]) {
        if (completion) {
            completion(NO, [NSError errorWithDomain:@"OTDownloads" code:-2
                                           userInfo:@{NSLocalizedDescriptionKey: @"Ya se está descargando"}], nil);
        }
        return;
    }
    if ([[OTStore sharedStore] isDownloaded:item]) {
        if (completion) {
            completion(YES, nil, [[OTStore sharedStore] localPathForItem:item]);
        }
        return;
    }

    self.progressBlocks[item.itemId] = [progress copy];
    self.completionBlocks[item.itemId] = [completion copy];
    self.pendingItems[item.itemId] = item;
    [[NSNotificationCenter defaultCenter] postNotificationName:OTDownloadsDidChangeNotification
                                                        object:self
                                                      userInfo:@{@"itemId": item.itemId, @"progress": @0.0}];

    __weak typeof(self) weakSelf = self;
    [[OTInnertube shared] streamURLForVideo:item.itemId completion:^(NSURL *url, NSString *mimeType, NSString *clientName, NSError *error) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) {
            return;
        }
        if (!url) {
            [strongSelf finishItemId:item.itemId success:NO error:error path:nil];
            return;
        }
        OTDownloadJob *job = [[OTDownloadJob alloc] init];
        job.itemId = item.itemId;
        job.item = item;
        job.url = url;
        job.userAgent = [[OTInnertube shared] userAgentForClientName:clientName];
        strongSelf.jobs[item.itemId] = job;
        [strongSelf probeSizeForJob:job];
    }];
}

- (void)probeSizeForJob:(OTDownloadJob *)job
{
    NSMutableURLRequest *head = [NSMutableURLRequest requestWithURL:job.url
                                                        cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
                                                    timeoutInterval: 20.0];
    head.HTTPMethod = @"HEAD";
    if (job.userAgent.length > 0) {
        [head setValue:job.userAgent forHTTPHeaderField:@"User-Agent"];
    }
    __weak typeof(self) weakSelf = self;
    NSURLSessionDataTask *task = [self.session dataTaskWithRequest:head
                                                completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) {
            return;
        }
        OTDownloadJob *current = strongSelf.jobs[job.itemId];
        if (current != job) {
            return;
        }
        long long size = -1;
        if (!error && [response isKindOfClass:[NSHTTPURLResponse class]]) {
            NSHTTPURLResponse *http = (NSHTTPURLResponse *)response;
            if (http.statusCode >= 200 && http.statusCode < 400) {
                size = http.expectedContentLength;
            }
        }
        if (size > 0) {
            [strongSelf beginConnectionsForJob:job totalSize:size];
        } else {
            [strongSelf probeRangeForJob:job];
        }
    }];
    [task resume];
}

- (void)probeRangeForJob:(OTDownloadJob *)job
{
    // Algunos CDN no responden HEAD: se pide un solo byte con Range para
    // conocer el tamano total. Si el servidor ignora Range (200), esa misma
    // tarea se convierte en la descarga de una sola conexion.
    job.probing = YES;
    job.generation++;
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:job.url
                                                            cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
                                                        timeoutInterval: 30.0];
    [request setValue:@"bytes=0-0" forHTTPHeaderField:@"Range"];
    if (job.userAgent.length > 0) {
        [request setValue:job.userAgent forHTTPHeaderField:@"User-Agent"];
    }
    NSURLSessionDataTask *task = [self.session dataTaskWithRequest:request];
    task.taskDescription = [NSString stringWithFormat:@"%@|%ld|p", job.itemId, (long)job.generation];
    job.probeTask = task;
    [task resume];
}

- (void)beginConnectionsForJob:(OTDownloadJob *)job totalSize:(long long)totalSize
{
    if (self.jobs[job.itemId] != job) {
        return;
    }
    job.totalSize = totalSize;
    if (totalSize < 256 * 1024) {
        [self restartJobAsSingleConnection:job];
        return;
    }
    job.connectionCount = totalSize >= 1024 * 1024 ? 8 : 4;
    job.generation++;
    job.probing = NO;
    job.receivedTotal = 0;
    job.lastReported = 0.0;
    job.segments = [NSMutableArray array];
    for (NSInteger i = 0; i < job.connectionCount; i++) {
        OTDownloadSegment *segment = [[OTDownloadSegment alloc] init];
        segment.start = totalSize * i / job.connectionCount;
        segment.end = totalSize * (i + 1) / job.connectionCount - 1;
        if (segment.end < segment.start) {
            segment.end = segment.start;
        }
        segment.expected = segment.end - segment.start + 1;
        [job.segments addObject:segment];
        [self startSegmentAtIndex:i job:job];
    }
}

- (void)restartJobAsSingleConnection:(OTDownloadJob *)job
{
    job.generation++;
    job.probing = NO;
    job.connectionCount = 1;
    job.receivedTotal = 0;
    job.lastReported = 0.0;
    job.segments = [NSMutableArray array];
    OTDownloadSegment *segment = [[OTDownloadSegment alloc] init];
    segment.start = 0;
    segment.end = job.totalSize > 0 ? job.totalSize - 1 : -1;
    segment.expected = job.totalSize > 0 ? job.totalSize : -1;
    [job.segments addObject:segment];
    [self startSegmentAtIndex:0 job:job];
}

- (void)startSegmentAtIndex:(NSInteger)index job:(OTDownloadJob *)job
{
    if (index < 0 || index >= (NSInteger)job.segments.count || self.jobs[job.itemId] != job) {
        return;
    }
    OTDownloadSegment *segment = job.segments[index];
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:job.url
                                                            cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
                                                        timeoutInterval: 30.0];
    if (job.totalSize > 0 && segment.end >= segment.start && segment.end > 0) {
        NSString *range = [NSString stringWithFormat:@"bytes=%lld-%lld", segment.start, segment.end];
        [request setValue:range forHTTPHeaderField:@"Range"];
    }
    if (job.userAgent.length > 0) {
        [request setValue:job.userAgent forHTTPHeaderField:@"User-Agent"];
    }
    NSURLSessionDataTask *task = [self.session dataTaskWithRequest:request];
    task.taskDescription = [NSString stringWithFormat:@"%@|%ld|%ld",
                            job.itemId, (long)job.generation, (long)index];
    segment.task = task;
    [task resume];
}

- (void)cancelItem:(OTItem *)item
{
    NSString *itemId = item.itemId;
    if (itemId.length == 0) {
        return;
    }
    OTDownloadJob *job = self.jobs[itemId];
    NSMutableArray<NSURLSessionTask *> *tasks = [NSMutableArray array];
    if (job.probeTask) {
        [tasks addObject:job.probeTask];
    }
    for (OTDownloadSegment *segment in job.segments) {
        if (segment.task) {
            [tasks addObject:segment.task];
        }
    }
    [self cleanupItemId:itemId];
    for (NSURLSessionTask *task in tasks) {
        [task cancel];
    }
    NSError *cancelled = [NSError errorWithDomain:NSURLErrorDomain code:NSURLErrorCancelled userInfo:nil];
    [[NSNotificationCenter defaultCenter] postNotificationName:OTDownloadsDidChangeNotification
                                                        object:self
                                                      userInfo:@{@"itemId": itemId,
                                                                 @"success": @NO,
                                                                 @"error": cancelled}];
}

#pragma mark - NSURLSessionDataDelegate

- (void)parseTaskDescription:(NSString *)description
                   intoItemId:(NSString **)outItemId
                   generation:(NSInteger *)outGeneration
                         kind:(NSString **)outKind
{
    NSArray *parts = [description componentsSeparatedByString:@"|"];
    if (parts.count < 3) {
        if (outItemId) *outItemId = description;
        if (outGeneration) *outGeneration = 0;
        if (outKind) *outKind = @"0";
        return;
    }
    if (outItemId) *outItemId = parts[0];
    if (outGeneration) *outGeneration = [parts[1] integerValue];
    if (outKind) *outKind = parts[2];
}

- (long long)totalSizeFromContentRange:(NSString *)contentRange
{
    if (contentRange.length == 0) {
        return -1;
    }
    NSRange slash = [contentRange rangeOfString:@"/"];
    if (slash.location == NSNotFound) {
        return -1;
    }
    NSString *tail = [contentRange substringFromIndex:slash.location + 1];
    tail = [tail stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if ([tail isEqualToString:@"*"]) {
        return -1;
    }
    return [tail longLongValue];
}

- (void)failJob:(OTDownloadJob *)job error:(NSError *)error
{
    if (!job || self.jobs[job.itemId] != job) {
        return;
    }
    NSString *itemId = job.itemId;
    NSMutableArray<NSURLSessionTask *> *tasks = [NSMutableArray array];
    if (job.probeTask) [tasks addObject:job.probeTask];
    for (OTDownloadSegment *segment in job.segments) {
        if (segment.task) [tasks addObject:segment.task];
    }
    [self finishItemId:itemId success:NO error:error path:nil];
    for (NSURLSessionTask *task in tasks) {
        [task cancel];
    }
}

- (void)URLSession:(NSURLSession *)session
          dataTask:(NSURLSessionDataTask *)dataTask
didReceiveResponse:(NSURLResponse *)response
 completionHandler:(void (^)(NSURLSessionResponseDisposition))completionHandler
{
    NSString *itemId = nil;
    NSInteger generation = 0;
    NSString *kind = nil;
    [self parseTaskDescription:dataTask.taskDescription intoItemId:&itemId generation:&generation kind:&kind];
    OTDownloadJob *job = self.jobs[itemId];
    if (!job || job.generation != generation) {
        completionHandler(NSURLSessionResponseCancel);
        return;
    }
    NSInteger statusCode = 0;
    if ([response isKindOfClass:[NSHTTPURLResponse class]]) {
        statusCode = ((NSHTTPURLResponse *)response).statusCode;
    }
    if (statusCode >= 400) {
        completionHandler(NSURLSessionResponseCancel);
        NSError *error = [NSError errorWithDomain:@"OTDownloads" code:statusCode
                                         userInfo:@{NSLocalizedDescriptionKey:
                                                        [NSString stringWithFormat:@"El servidor devolvió %ld", (long)statusCode]}];
        [self failJob:job error:error];
        return;
    }

    if ([kind isEqualToString:@"p"] && job.probing) {
        if (statusCode == 200) {
            // El servidor ignoro Range: esta misma tarea ya trae el archivo completo.
            job.probing = NO;
            job.probeTask = nil;
            job.connectionCount = 1;
            job.totalSize = response.expectedContentLength > 0 ? response.expectedContentLength : -1;
            job.generation++;
            OTDownloadSegment *segment = [[OTDownloadSegment alloc] init];
            segment.start = 0;
            segment.end = job.totalSize > 0 ? job.totalSize - 1 : -1;
            segment.expected = job.totalSize;
            segment.task = dataTask;
            [job.segments removeAllObjects];
            [job.segments addObject:segment];
            dataTask.taskDescription = [NSString stringWithFormat:@"%@|%ld|0",
                                        job.itemId, (long)job.generation];
            completionHandler(NSURLSessionResponseAllow);
            return;
        }
        if (statusCode == 206) {
            long long total = [self totalSizeFromContentRange:[((NSHTTPURLResponse *)response) allHeaderFields][@"Content-Range"]];
            if (total > 0) {
                job.totalSize = total;
                job.probing = NO;
                job.probeTask = nil;
                job.generation++;
                completionHandler(NSURLSessionResponseCancel);
                if (total >= 256 * 1024) {
                    NSInteger connections = total >= 1024 * 1024 ? 8 : 4;
                    job.connectionCount = connections;
                    job.receivedTotal = 0;
                    job.lastReported = 0.0;
                    job.segments = [NSMutableArray array];
                    for (NSInteger i = 0; i < connections; i++) {
                        OTDownloadSegment *segment = [[OTDownloadSegment alloc] init];
                        segment.start = total * i / connections;
                        segment.end = total * (i + 1) / connections - 1;
                        if (segment.end < segment.start) segment.end = segment.start;
                        segment.expected = segment.end - segment.start + 1;
                        [job.segments addObject:segment];
                        [self startSegmentAtIndex:i job:job];
                    }
                } else {
                    [self restartJobAsSingleConnection:job];
                }
                return;
            }
        }
        // Respuesta inesperada al sondeo: se descarta y se intenta una descarga completa.
        job.probing = NO;
        job.probeTask = nil;
        job.generation++;
        completionHandler(NSURLSessionResponseCancel);
        [self restartJobAsSingleConnection:job];
        return;
    }

    NSInteger segmentIndex = [kind integerValue];
    if ([kind isEqualToString:@"p"] || segmentIndex < 0 ||
        segmentIndex >= (NSInteger)job.segments.count) {
        completionHandler(NSURLSessionResponseCancel);
        return;
    }
    OTDownloadSegment *segment = job.segments[segmentIndex];

    if (job.connectionCount > 1 && statusCode != 206) {
        // El servidor no acepto las conexiones por rangos: reintenta con una
        // sola conexion completa, sin duplicar bytes ya recibidos.
        completionHandler(NSURLSessionResponseCancel);
        NSArray *oldSegments = [job.segments copy];
        [self restartJobAsSingleConnection:job];
        for (OTDownloadSegment *old in oldSegments) {
            if (old.task && old.task != segment.task) {
                [old.task cancel];
            }
        }
        return;
    }

    long long expected = response.expectedContentLength;
    if (job.connectionCount > 1) {
        expected = segment.end - segment.start + 1;
    } else if (expected <= 0 && job.totalSize > 0) {
        expected = job.totalSize;
    }
    if (expected > 0) {
        segment.expected = expected;
        if (job.totalSize <= 0) {
            job.totalSize = expected;
        }
    }
    completionHandler(NSURLSessionResponseAllow);
}

- (void)URLSession:(NSURLSession *)session
          dataTask:(NSURLSessionDataTask *)dataTask
    didReceiveData:(NSData *)data
{
    NSString *itemId = nil;
    NSInteger generation = 0;
    NSString *kind = nil;
    [self parseTaskDescription:dataTask.taskDescription intoItemId:&itemId generation:&generation kind:&kind];
    OTDownloadJob *job = self.jobs[itemId];
    if (!job || job.generation != generation || [kind isEqualToString:@"p"]) {
        return;
    }
    NSInteger segmentIndex = [kind integerValue];
    if (segmentIndex < 0 || segmentIndex >= (NSInteger)job.segments.count) {
        return;
    }
    OTDownloadSegment *segment = job.segments[segmentIndex];
    [segment.data appendData:data];
    segment.received += (long long)data.length;
    job.receivedTotal += (long long)data.length;

    double progress = 0.0;
    if (job.totalSize > 0) {
        progress = MIN(1.0, (double)job.receivedTotal / (double)job.totalSize);
    } else if (segment.expected > 0) {
        progress = MIN(1.0, (double)segment.received / (double)segment.expected);
    } else {
        return;
    }
    if (progress - job.lastReported > 0.01 || progress >= 1.0) {
        job.lastReported = progress;
        OTDownloadProgress block = self.progressBlocks[itemId];
        if (block) {
            block(progress);
        }
        [[NSNotificationCenter defaultCenter] postNotificationName:OTDownloadsDidChangeNotification
                                                            object:self
                                                          userInfo:@{@"itemId": itemId, @"progress": @(progress)}];
    }
}

- (void)URLSession:(NSURLSession *)session
              task:(NSURLSessionTask *)task
didCompleteWithError:(NSError *)error
{
    NSString *itemId = nil;
    NSInteger generation = 0;
    NSString *kind = nil;
    [self parseTaskDescription:task.taskDescription intoItemId:&itemId generation:&generation kind:&kind];
    OTDownloadJob *job = self.jobs[itemId];
    if (!job || job.generation != generation) {
        return;
    }
    if ([kind isEqualToString:@"p"]) {
        if (error) {
            OTDownloadJob *current = job;
            current.probing = NO;
            current.probeTask = nil;
            if (current.generation == generation) {
                current.generation++;
                [self restartJobAsSingleConnection:current];
            }
        }
        return;
    }
    NSInteger segmentIndex = [kind integerValue];
    if (segmentIndex < 0 || segmentIndex >= (NSInteger)job.segments.count) {
        return;
    }
    OTDownloadSegment *segment = job.segments[segmentIndex];

    BOOL truncated = NO;
    if (!error && segment.expected > 0 && segment.data.length < segment.expected) {
        truncated = YES;
    }
    if (error || truncated) {
        if (error && error.code == NSURLErrorCancelled) {
            return;
        }
        if (segment.retries < 2) {
            segment.retries++;
            long long oldLength = segment.received;
            segment.received = 0;
            segment.data = [NSMutableData data];
            segment.completed = NO;
            job.receivedTotal = MAX(0, job.receivedTotal - oldLength);
            [self startSegmentAtIndex:segmentIndex job:job];
            return;
        }
        NSError *finalError = error ?: [NSError errorWithDomain:@"OTDownloads" code:-5
                                                       userInfo:@{NSLocalizedDescriptionKey: @"Descarga incompleta"}];
        [self failJob:job error:finalError];
        return;
    }

    segment.completed = YES;
    for (OTDownloadSegment *entry in job.segments) {
        if (!entry.completed) {
            return;
        }
    }
    [self finishJobSuccess:job];
}

- (void)finishJobSuccess:(OTDownloadJob *)job
{
    if (!job || self.jobs[job.itemId] != job) {
        return;
    }
    long long capacity = job.totalSize > 0 ? job.totalSize : 0;
    for (OTDownloadSegment *segment in job.segments) {
        if (capacity <= 0) {
            capacity += segment.data.length;
        }
    }
    NSMutableData *data = [NSMutableData dataWithCapacity:(NSUInteger)MAX(0, capacity)];
    for (OTDownloadSegment *segment in job.segments) {
        if (segment.expected > 0 && segment.data.length > segment.expected) {
            NSData *cut = [segment.data subdataWithRange:NSMakeRange(0, (NSUInteger)segment.expected)];
            [data appendData:cut];
        } else {
            [data appendData:segment.data];
        }
    }
    if (data.length == 0) {
        NSError *emptyError = [NSError errorWithDomain:@"OTDownloads" code:-3
                                              userInfo:@{NSLocalizedDescriptionKey: @"Descarga vacía"}];
        [self failJob:job error:emptyError];
        return;
    }

    OTItem *stored = job.item ?: self.pendingItems[job.itemId];
    NSString *baseName = job.itemId;
    if (stored) {
        baseName = stored.artistsText.length > 0
            ? [NSString stringWithFormat:@"%@ - %@", stored.title, stored.artistsText]
            : (stored.title ?: job.itemId);
    }
    NSString *fileName = [NSString stringWithFormat:@"%@ [%@].m4a",
                          [self sanitizedName:baseName], job.itemId];
    NSString *directory = [[OTStore sharedStore] downloadsDirectory];
    NSString *path = [directory stringByAppendingPathComponent:fileName];
    NSError *writeError = nil;
    BOOL written = [data writeToFile:path options:NSDataWritingAtomic error:&writeError];
    if (!written) {
        [self failJob:job error:writeError];
        return;
    }
    if (stored) {
        [[OTStore sharedStore] registerDownload:stored path:path];
    }
    [self finishItemId:job.itemId success:YES error:nil path:path];
}

- (NSString *)sanitizedName:(NSString *)name
{
    NSCharacterSet *invalid = [NSCharacterSet characterSetWithCharactersInString:@"/\\:*?\"<>|"];
    NSString *clean = [[name componentsSeparatedByCharactersInSet:invalid] componentsJoinedByString:@"-"];
    if (clean.length > 70) {
        clean = [clean substringToIndex:70];
    }
    return clean.length > 0 ? clean : @"Cancion";
}

- (void)finishItemId:(NSString *)itemId success:(BOOL)success error:(NSError *)error path:(NSString *)path
{
    OTDownloadCompletion completion = self.completionBlocks[itemId];
    OTDownloadProgress progress = self.progressBlocks[itemId];
    if (success && progress) {
        progress(1.0);
    }
    [self cleanupItemId:itemId];
    NSMutableDictionary *info = [NSMutableDictionary dictionary];
    info[@"itemId"] = itemId ?: @"";
    info[@"success"] = @(success);
    if (path) info[@"path"] = path;
    if (error) info[@"error"] = error;
    [[NSNotificationCenter defaultCenter] postNotificationName:OTDownloadsDidChangeNotification
                                                        object:self
                                                      userInfo:info];
    if (success) {
        [[NSNotificationCenter defaultCenter] postNotificationName:@"OTLibraryDidChangeNotification" object:nil];
    }
    if (completion) {
        completion(success, error, path);
    }
}

- (void)cleanupItemId:(NSString *)itemId
{
    [self.jobs removeObjectForKey:itemId];
    [self.progressBlocks removeObjectForKey:itemId];
    [self.completionBlocks removeObjectForKey:itemId];
    [self.pendingItems removeObjectForKey:itemId];
}

@end
