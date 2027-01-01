//
//  OTPersonalFeedViewController.m
//  OpenTune 9
//

#import "OTPersonalFeedViewController.h"
#import "OTTheme.h"
#import "OTStore.h"
#import "OTInnertube.h"
#import "OTPlayer.h"
#import "OTComponents.h"
#import "OTRootViewController.h"

static NSString *const OTPersonalFeedPlaylistKey = @"ot.personalFeedPlaylistId";

#pragma mark - Cabecera de fuente

@interface OTPersonalFeedSourceView : UIView
@property (nonatomic, strong) UIView *cardView;
@property (nonatomic, strong) OTMosaicView *mosaicView;
@property (nonatomic, strong) UILabel *eyebrowLabel;
@property (nonatomic, strong) UILabel *nameLabel;
@property (nonatomic, strong) UILabel *detailLabel;
@property (nonatomic, strong) UIButton *changeButton;
- (CGFloat)preferredHeight;
- (void)configureWithPlaylist:(OTPlaylist *)playlist detail:(NSString *)detail;
@end

@implementation OTPersonalFeedSourceView

- (instancetype)initWithFrame:(CGRect)frame
{
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = [OTTheme background];

        _cardView = [[UIView alloc] initWithFrame:CGRectZero];
        _cardView.backgroundColor = [OTTheme surface];
        _cardView.layer.cornerRadius = 22.0;
        _cardView.layer.borderWidth = 1.0;
        _cardView.layer.borderColor = [OTTheme cardBorder].CGColor;
        [self addSubview:_cardView];

        _mosaicView = [[OTMosaicView alloc] initWithFrame:CGRectZero];
        _mosaicView.layer.cornerRadius = 14.0;
        _mosaicView.clipsToBounds = YES;
        [_cardView addSubview:_mosaicView];

        _eyebrowLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _eyebrowLabel.font = [OTTheme font:11.0 weight:UIFontWeightBold];
        _eyebrowLabel.textColor = [OTTheme primary];
        _eyebrowLabel.text = @"FEED BASADO EN";
        [_cardView addSubview:_eyebrowLabel];

        _nameLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _nameLabel.font = [OTTheme titleMedium];
        _nameLabel.textColor = [OTTheme text];
        _nameLabel.numberOfLines = 1;
        [_cardView addSubview:_nameLabel];

        _detailLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _detailLabel.font = [OTTheme bodySmall];
        _detailLabel.textColor = [OTTheme secondaryText];
        _detailLabel.numberOfLines = 1;
        [_cardView addSubview:_detailLabel];

        _changeButton = OTPillButton(@"Cambiar", OTIconPlaylist, NO);
        _changeButton.layer.cornerRadius = 18.0;
        _changeButton.contentEdgeInsets = UIEdgeInsetsMake(0, 12, 0, 14);
        _changeButton.titleEdgeInsets = UIEdgeInsetsMake(0, 5, 0, -5);
        [_cardView addSubview:_changeButton];
    }
    return self;
}

- (CGFloat)preferredHeight
{
    return 114.0;
}

- (void)configureWithPlaylist:(OTPlaylist *)playlist detail:(NSString *)detail
{
    self.nameLabel.text = playlist.name ?: @"Lista";
    self.detailLabel.text = detail ?: @"";
    NSMutableArray<NSString *> *mosaic = [NSMutableArray array];
    for (OTItem *item in playlist.items) {
        if (item.thumbnailURL.length > 0) {
            [mosaic addObject:item.thumbnailURL];
            if (mosaic.count == 4) {
                break;
            }
        }
    }
    [self.mosaicView setImageURLs:mosaic];
    [self setNeedsLayout];
}

- (void)layoutSubviews
{
    [super layoutSubviews];
    CGFloat width = self.bounds.size.width;
    self.cardView.frame = CGRectMake(16.0, 6.0, width - 32.0, 96.0);
    CGFloat cardW = self.cardView.bounds.size.width;
    self.mosaicView.frame = CGRectMake(14.0, 20.0, 56.0, 56.0);

    CGFloat buttonWidth = 108.0;
    CGFloat buttonHeight = 36.0;
    self.changeButton.frame = CGRectMake(cardW - 12.0 - buttonWidth,
                                         (96.0 - buttonHeight) / 2.0,
                                         buttonWidth,
                                         buttonHeight);
    CGFloat textX = 82.0;
    CGFloat textW = MAX(80.0, cardW - textX - buttonWidth - 24.0);
    self.eyebrowLabel.frame = CGRectMake(textX, 15.0, textW, 14.0);
    self.nameLabel.frame = CGRectMake(textX, 31.0, textW, 24.0);
    self.detailLabel.frame = CGRectMake(textX, 57.0, textW, 18.0);
}

@end

#pragma mark - Controlador

@interface OTPersonalFeedViewController ()
@property (nonatomic, copy) NSString *sourcePlaylistId;
@property (nonatomic, strong) OTPersonalFeedSourceView *sourceHeaderView;
@property (nonatomic, assign) NSUInteger generation;
@property (nonatomic, assign) BOOL generating;
@end

@implementation OTPersonalFeedViewController

- (instancetype)init
{
    self = [super init];
    if (self) {
        self.screenTitle = @"Feed";
        NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
        _sourcePlaylistId = [[defaults stringForKey:OTPersonalFeedPlaylistKey] copy] ?: @"";
    }
    return self;
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.screenTitle = @"Feed";

    [self.rightButton setImage:[OTTheme icon:OTIconRefresh size:22] forState:UIControlStateNormal];
    self.rightButton.tintColor = [OTTheme text];
    self.rightButton.accessibilityLabel = @"Actualizar feed";
    [self.rightButton addTarget:self action:@selector(regenerateFeed) forControlEvents:UIControlEventTouchUpInside];
    self.rightButton.hidden = YES;

    self.sourceHeaderView = [[OTPersonalFeedSourceView alloc]
        initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, 114.0)];
    [self.sourceHeaderView.changeButton addTarget:self
                                           action:@selector(showPlaylistChooser)
                                 forControlEvents:UIControlEventTouchUpInside];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(handleLibraryChange)
                                                 name:@"OTLibraryDidChangeNotification"
                                               object:nil];

    OTPlaylist *source = [self currentSourcePlaylist];
    if (source) {
        [self updateSourceHeader];
        if (source.items.count > 0) {
            [self reloadContent];
        } else {
            [self presentEmptyStateWithTitle:@"Lista vacía"
                                     subtitle:@"Añade canciones a esta lista o elige otra para crear tu feed."
                                  actionTitle:@"Cambiar lista"];
        }
    } else {
        self.sourcePlaylistId = @"";
        [self presentEmptyStateWithTitle:@"Tu feed personal"
                                 subtitle:@"Elige una lista y prepararemos recomendaciones con música parecida a la suya."
                              actionTitle:@"Elegir lista"];
    }
}

- (void)viewWillAppear:(BOOL)animated
{
    [super viewWillAppear:animated];
    OTPlaylist *source = [self currentSourcePlaylist];
    if (self.sourcePlaylistId.length > 0 && !source) {
        self.sourcePlaylistId = @"";
        [[NSUserDefaults standardUserDefaults] removeObjectForKey:OTPersonalFeedPlaylistKey];
        self.generation++;
        self.generating = NO;
        [self updateSourceHeader];
        [self presentEmptyStateWithTitle:@"Tu feed personal"
                                 subtitle:@"Elige una lista y prepararemos recomendaciones con música parecida a la suya."
                              actionTitle:@"Elegir lista"];
        return;
    }
    [self updateSourceHeader];
}

- (void)viewDidLayoutSubviews
{
    [super viewDidLayoutSubviews];
    if (self.tableView.tableHeaderView == self.sourceHeaderView) {
        CGFloat width = self.view.bounds.size.width;
        self.sourceHeaderView.frame = CGRectMake(0, 0, width, [self.sourceHeaderView preferredHeight]);
    }
}

#pragma mark - Fuente

- (OTPlaylist *)currentSourcePlaylist
{
    if (self.sourcePlaylistId.length == 0) {
        return nil;
    }
    return [[OTStore sharedStore] playlistWithId:self.sourcePlaylistId];
}

- (void)updateSourceHeader
{
    OTPlaylist *playlist = [self currentSourcePlaylist];
    if (!playlist) {
        self.tableHeaderView = nil;
        self.rightButton.hidden = YES;
        return;
    }
    self.tableHeaderView = self.sourceHeaderView;
    CGFloat width = self.view.bounds.size.width;
    self.sourceHeaderView.frame = CGRectMake(0, 0, width, [self.sourceHeaderView preferredHeight]);
    NSString *detail;
    if (self.generating) {
        detail = @"Buscando música parecida…";
    } else {
        NSUInteger count = playlist.items.count;
        detail = [NSString stringWithFormat:@"%lu %@ · recomendaciones por estilo",
                  (unsigned long)count, count == 1 ? @"canción" : @"canciones"];
    }
    [self.sourceHeaderView configureWithPlaylist:playlist detail:detail];
    self.rightButton.hidden = (playlist.items.count == 0);
    self.rightButton.enabled = !self.generating;
    self.rightButton.alpha = self.generating ? 0.45 : 1.0;
}

- (void)handleLibraryChange
{
    OTPlaylist *playlist = [self currentSourcePlaylist];
    if (self.sourcePlaylistId.length > 0 && !playlist) {
        self.sourcePlaylistId = @"";
        [[NSUserDefaults standardUserDefaults] removeObjectForKey:OTPersonalFeedPlaylistKey];
        self.generation++;
        self.generating = NO;
        [self updateSourceHeader];
        [self presentEmptyStateWithTitle:@"Tu feed personal"
                                 subtitle:@"Elige una lista y prepararemos recomendaciones con música parecida a la suya."
                              actionTitle:@"Elegir lista"];
        return;
    }
    [self updateSourceHeader];
}

- (void)showPlaylistChooser
{
    NSArray<OTPlaylist *> *playlists = [[OTStore sharedStore] playlists];
    NSMutableArray<OTPlaylist *> *usable = [NSMutableArray array];
    for (OTPlaylist *playlist in playlists) {
        if (playlist.playlistId.length > 0) {
            [usable addObject:playlist];
        }
    }
    if (usable.count == 0) {
        [OTTheme showToast:@"Primero crea una lista en Biblioteca" inView:self.view];
        return;
    }

    __weak typeof(self) weakSelf = self;
    NSMutableArray<OTSheetAction *> *actions = [NSMutableArray array];
    for (OTPlaylist *playlist in usable) {
        NSUInteger count = playlist.items.count;
        NSString *subtitle = count == 0
            ? @"Vacía"
            : [NSString stringWithFormat:@"%lu %@", (unsigned long)count,
               count == 1 ? @"canción" : @"canciones"];
        if ([playlist.playlistId isEqualToString:self.sourcePlaylistId]) {
            subtitle = [subtitle stringByAppendingString:@" · En uso"];
        }
        NSString *playlistId = [playlist.playlistId copy];
        [actions addObject:[OTSheetAction actionWithTitle:playlist.name ?: @"Lista"
                                                    subtitle:subtitle
                                                        icon:OTIconPlaylist
                                                     handler:^{
            [weakSelf selectSourcePlaylistId:playlistId];
        }]];
    }
    [actions addObject:[OTSheetAction actionWithTitle:@"Cancelar" icon:OTIconClose handler:nil]];
    OTSheetViewController *sheet = [OTSheetViewController sheetWithTitle:@"Elige una lista"
                                                                subtitle:@"El feed se basará en sus canciones, artistas y estilo"
                                                                 actions:actions];
    [sheet presentFrom:self];
}

- (void)selectSourcePlaylistId:(NSString *)playlistId
{
    OTPlaylist *playlist = [[OTStore sharedStore] playlistWithId:playlistId];
    if (!playlist) {
        return;
    }
    if (playlist.items.count == 0) {
        [OTTheme showToast:@"Esa lista no tiene canciones" inView:self.view];
        return;
    }
    self.sourcePlaylistId = [playlistId copy] ?: @"";
    [[NSUserDefaults standardUserDefaults] setObject:self.sourcePlaylistId
                                              forKey:OTPersonalFeedPlaylistKey];
    [[NSUserDefaults standardUserDefaults] synchronize];
    [self updateSourceHeader];
    [self reloadContent];
}

- (void)regenerateFeed
{
    OTPlaylist *playlist = [self currentSourcePlaylist];
    if (!playlist || playlist.items.count == 0) {
        [self showPlaylistChooser];
        return;
    }
    [self reloadContent];
}

#pragma mark - Estados

- (void)presentEmptyStateWithTitle:(NSString *)title subtitle:(NSString *)subtitle actionTitle:(NSString *)actionTitle
{
    [self setFeedSections:@[] continuation:nil append:NO];
    [self showLoadingIndicator:NO];
    self.emptyView.hidden = NO;
    __weak typeof(self) weakSelf = self;
    [self.emptyView configureWithIcon:OTIconTrending
                                title:title
                             subtitle:subtitle
                          actionTitle:actionTitle
                               action:^{
        [weakSelf showPlaylistChooser];
    }];
    [self updateSourceHeader];
}

- (void)presentGenerationError:(NSError *)error
{
    [self setFeedSections:@[] continuation:nil append:NO];
    [self showLoadingIndicator:NO];
    self.emptyView.hidden = NO;
    __weak typeof(self) weakSelf = self;
    NSString *subtitle = error.localizedDescription ?: @"Inténtalo de nuevo en unos momentos.";
    [self.emptyView configureWithIcon:OTIconWifi
                                title:@"No se pudo crear el feed"
                             subtitle:subtitle
                          actionTitle:@"Reintentar"
                               action:^{
        [weakSelf reloadContent];
    }];
}

#pragma mark - Generacion

- (NSString *)cleanText:(NSString *)text
{
    if (![text isKindOfClass:[NSString class]]) {
        return @"";
    }
    return [text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
}

- (NSString *)artistFromItem:(OTItem *)item
{
    NSString *artist = [self cleanText:item.artistsText];
    if (artist.length > 0 &&
        [artist caseInsensitiveCompare:@"Archivo local"] != NSOrderedSame &&
        [artist caseInsensitiveCompare:@"OpenTune"] != NSOrderedSame) {
        NSArray *pieces = [artist componentsSeparatedByCharactersInSet:
                           [NSCharacterSet characterSetWithCharactersInString:@",&/"]];
        for (NSString *piece in pieces) {
            NSString *candidate = [self cleanText:piece];
            NSRange feat = [candidate rangeOfString:@" feat" options:NSCaseInsensitiveSearch];
            if (feat.location == NSNotFound) {
                feat = [candidate rangeOfString:@" ft." options:NSCaseInsensitiveSearch];
            }
            if (feat.location != NSNotFound) {
                candidate = [self cleanText:[candidate substringToIndex:feat.location]];
            }
            if (candidate.length > 0) {
                return candidate;
            }
        }
    }
    return @"";
}

- (NSString *)titleQueryFromItem:(OTItem *)item
{
    NSString *title = [self cleanText:item.title];
    if (title.length == 0 && item.localPath.length > 0) {
        title = [[item.localPath lastPathComponent] stringByDeletingPathExtension];
    }
    if (title.length == 0) {
        return @"";
    }
    NSArray *dash = [title componentsSeparatedByString:@" - "];
    if (dash.count >= 2) {
        NSString *tail = [self cleanText:[[dash subarrayWithRange:NSMakeRange(1, dash.count - 1)]
                                          componentsJoinedByString:@" - "]];
        if (tail.length > 0) {
            return tail;
        }
    }
    return title;
}

- (NSArray<NSDictionary *> *)seedQueriesForPlaylist:(OTPlaylist *)playlist
{
    NSMutableArray<NSString *> *artistOrder = [NSMutableArray array];
    NSMutableDictionary<NSString *, NSNumber *> *artistCounts = [NSMutableDictionary dictionary];
    NSMutableDictionary<NSString *, NSNumber *> *artistOrderIndex = [NSMutableDictionary dictionary];
    for (OTItem *item in playlist.items) {
        NSString *artist = [self artistFromItem:item];
        if (artist.length == 0) {
            continue;
        }
        NSString *key = [artist lowercaseString];
        NSNumber *existing = artistCounts[key];
        if (existing) {
            artistCounts[key] = @(existing.integerValue + 1);
        } else {
            artistCounts[key] = @1;
            artistOrderIndex[key] = @(artistOrder.count);
            [artistOrder addObject:artist];
        }
    }
    [artistOrder sortUsingComparator:^NSComparisonResult(NSString *a, NSString *b) {
        NSInteger ca = [artistCounts[[a lowercaseString]] integerValue];
        NSInteger cb = [artistCounts[[b lowercaseString]] integerValue];
        if (ca != cb) {
            return ca > cb ? NSOrderedAscending : NSOrderedDescending;
        }
        NSInteger ia = [artistOrderIndex[[a lowercaseString]] integerValue];
        NSInteger ib = [artistOrderIndex[[b lowercaseString]] integerValue];
        if (ia == ib) {
            return NSOrderedSame;
        }
        return ia < ib ? NSOrderedAscending : NSOrderedDescending;
    }];

    NSMutableArray<NSDictionary *> *queries = [NSMutableArray array];
    NSMutableSet<NSString *> *seen = [NSMutableSet set];
    for (NSString *artist in artistOrder) {
        NSString *key = [artist lowercaseString];
        if ([seen containsObject:key]) {
            continue;
        }
        [seen addObject:key];
        [queries addObject:@{@"query": artist,
                             @"title": [NSString stringWithFormat:@"Más de %@", artist]}];
        if (queries.count >= 4) {
            break;
        }
    }

    if (queries.count == 0) {
        for (OTItem *item in playlist.items) {
            NSString *title = [self titleQueryFromItem:item];
            if (title.length == 0) {
                continue;
            }
            NSString *key = [title lowercaseString];
            if ([seen containsObject:key]) {
                continue;
            }
            [seen addObject:key];
            [queries addObject:@{@"query": title,
                                 @"title": [NSString stringWithFormat:@"Parecido a %@", title]}];
            if (queries.count >= 3) {
                break;
            }
        }
    }
    return queries;
}

- (NSArray<OTItem *> *)playableItemsFromSections:(NSArray<OTSection *> *)sections limit:(NSInteger)limit
{
    NSMutableArray<OTItem *> *result = [NSMutableArray array];
    NSMutableSet<NSString *> *seen = [NSMutableSet set];
    for (OTSection *section in sections ?: @[]) {
        for (OTItem *item in section.items ?: @[]) {
            if (!item.isPlayable || item.itemId.length == 0 || item.isLocalFile) {
                continue;
            }
            if (item.type != OTItemTypeSong && item.type != OTItemTypeVideo) {
                continue;
            }
            if ([seen containsObject:item.itemId]) {
                continue;
            }
            [seen addObject:item.itemId];
            [result addObject:item];
            if ((NSInteger)result.count >= limit) {
                return result;
            }
        }
    }
    return result;
}

- (void)loadContent
{
    OTPlaylist *playlist = [self currentSourcePlaylist];
    if (!playlist) {
        [self presentEmptyStateWithTitle:@"Tu feed personal"
                                 subtitle:@"Elige una lista y prepararemos recomendaciones con música parecida a la suya."
                              actionTitle:@"Elegir lista"];
        return;
    }
    if (playlist.items.count == 0) {
        [self presentEmptyStateWithTitle:@"Lista vacía"
                                 subtitle:@"Añade canciones a esta lista o elige otra para crear tu feed."
                              actionTitle:@"Cambiar lista"];
        return;
    }

    NSUInteger token = ++self.generation;
    self.generating = YES;
    [self updateSourceHeader];
    if (!self.loadedOnce) {
        [self showLoadingIndicator:YES];
    }
    self.emptyView.hidden = YES;

    NSMutableSet<NSString *> *seedIds = [NSMutableSet set];
    NSMutableArray<OTItem *> *remoteSeeds = [NSMutableArray array];
    for (OTItem *item in playlist.items) {
        if (item.itemId.length > 0) {
            [seedIds addObject:item.itemId];
        }
        if (!item.isLocalFile && item.isPlayable && item.itemId.length >= 6 &&
            [remoteSeeds indexOfObjectPassingTest:^BOOL(OTItem *obj, NSUInteger idx, BOOL *stop) {
                return [obj.itemId isEqualToString:item.itemId];
            }] == NSNotFound) {
            [remoteSeeds addObject:item];
        }
    }
    NSArray<NSDictionary *> *queries = [self seedQueriesForPlaylist:playlist];
    NSArray<OTItem *> *radioSeeds = [remoteSeeds subarrayWithRange:NSMakeRange(0, MIN((NSUInteger)2, remoteSeeds.count))];

    if (radioSeeds.count == 0 && queries.count == 0) {
        self.generating = NO;
        [self presentGenerationError:[NSError errorWithDomain:@"OpenTune"
                                                         code:1
                                                     userInfo:@{NSLocalizedDescriptionKey:
                                                                    @"Esta lista no tiene suficiente información para buscar música parecida."}]];
        return;
    }

    dispatch_group_t group = dispatch_group_create();
    NSMutableArray<OTItem *> *radioItems = [NSMutableArray array];
    NSMutableDictionary<NSString *, NSArray<OTItem *> *> *queryResults = [NSMutableDictionary dictionary];
    __block NSError *lastError = nil;

    for (OTItem *seed in radioSeeds) {
        dispatch_group_enter(group);
        [[OTInnertube shared] nextForVideo:seed.itemId
                                playlistId:nil
                                     index:0
                                completion:^(NSArray<OTItem *> *items,
                                             NSInteger currentIndex,
                                             NSString *lyricsBrowseId,
                                             NSString *lyricsParams,
                                             NSError *error) {
            if (error) {
                lastError = error;
            } else {
                for (OTItem *candidate in items ?: @[]) {
                    if (candidate.isPlayable && candidate.itemId.length > 0 &&
                        ![seedIds containsObject:candidate.itemId]) {
                        [radioItems addObject:candidate];
                    }
                }
            }
            dispatch_group_leave(group);
        }];
    }

    for (NSDictionary *entry in queries) {
        NSString *query = entry[@"query"];
        if (query.length == 0) {
            continue;
        }
        dispatch_group_enter(group);
        [[OTInnertube shared] search:query
                              filter:OTSearchFilterSongs
                          completion:^(NSArray<OTSection *> *sections,
                                       NSString *continuation,
                                       NSError *error) {
            if (error) {
                lastError = error;
            } else {
                NSArray<OTItem *> *items = [self playableItemsFromSections:sections limit:14];
                if (items.count > 0) {
                    queryResults[query] = items;
                }
            }
            dispatch_group_leave(group);
        }];
    }

    __weak typeof(self) weakSelf = self;
    dispatch_group_notify(group, dispatch_get_main_queue(), ^{
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf || strongSelf.generation != token) {
            return;
        }
        [strongSelf finishGenerationWithRadioItems:radioItems
                                      queryResults:queryResults
                                           queries:queries
                                           seedIds:seedIds
                                             error:lastError];
    });
}

- (void)finishGenerationWithRadioItems:(NSArray<OTItem *> *)radioItems
                          queryResults:(NSDictionary<NSString *, NSArray<OTItem *> *> *)queryResults
                               queries:(NSArray<NSDictionary *> *)queries
                               seedIds:(NSSet<NSString *> *)seedIds
                                 error:(NSError *)error
{
    self.generating = NO;
    [self updateSourceHeader];

    NSMutableSet<NSString *> *seen = [seedIds mutableCopy] ?: [NSMutableSet set];
    NSMutableArray<OTSection *> *sections = [NSMutableArray array];

    NSMutableArray<OTItem *> *recommended = [NSMutableArray array];
    for (OTItem *item in radioItems ?: @[]) {
        if (item.itemId.length == 0 || [seen containsObject:item.itemId] ||
            !item.isPlayable || item.isLocalFile) {
            continue;
        }
        [seen addObject:item.itemId];
        [recommended addObject:item];
        if (recommended.count >= 25) {
            break;
        }
    }
    if (recommended.count > 0) {
        [sections addObject:[OTSection sectionWithTitle:@"Recomendado para ti"
                                                   items:recommended
                                                   style:OTSectionStyleList]];
    }

    for (NSDictionary *entry in queries) {
        NSString *query = entry[@"query"];
        NSString *sectionTitle = entry[@"title"];
        NSArray<OTItem *> *items = queryResults[query] ?: @[];
        NSMutableArray<OTItem *> *filtered = [NSMutableArray array];
        for (OTItem *item in items) {
            if (item.itemId.length == 0 || [seen containsObject:item.itemId]) {
                continue;
            }
            [seen addObject:item.itemId];
            [filtered addObject:item];
            if (filtered.count >= 12) {
                break;
            }
        }
        if (filtered.count > 0) {
            [sections addObject:[OTSection sectionWithTitle:sectionTitle
                                                       items:filtered
                                                       style:OTSectionStyleList]];
        }
    }

    if (sections.count == 0) {
        NSError *finalError = error;
        if (!finalError) {
            finalError = [NSError errorWithDomain:@"OpenTune"
                                             code:2
                                         userInfo:@{NSLocalizedDescriptionKey:
                                                        @"No se encontraron canciones parecidas. Prueba con otra lista."}];
        }
        [self presentGenerationError:finalError];
        return;
    }

    [self setFeedSections:sections continuation:nil append:NO];
    [self updateSourceHeader];
}

@end
