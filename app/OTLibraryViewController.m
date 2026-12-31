//
//  OTLibraryViewController.m
//  OpenTune 9
//

#import "OTLibraryViewController.h"
#import "OTTheme.h"
#import "OTStore.h"
#import "OTPlayer.h"
#import "OTRootViewController.h"
#import "OTSettingsViewController.h"
#import "OTComponents.h"
#import "OTNewPlaylistViewController.h"
#import "OTPlaylistDetailViewController.h"
#import "OTDiskBrowserViewController.h"
#import "OTLocalMedia.h"

typedef NS_ENUM(NSInteger, OTLibraryTab) {
    OTLibraryTabFavorites = 0,
    OTLibraryTabDownloads,
    OTLibraryTabPlaylists,
    OTLibraryTabHistory,
    OTLibraryTabStats
};

@interface OTLibraryViewController () <UICollectionViewDataSource, UICollectionViewDelegate>

@property (nonatomic, strong) OTAppBarView *appBar;
@property (nonatomic, strong) OTChipsView *chipsView;
@property (nonatomic, assign) OTLibraryTab tab;

@property (nonatomic, strong) UIView *headerContainer;
@property (nonatomic, strong) UIView *sortCard;
@property (nonatomic, strong) UILabel *sortLabel;
@property (nonatomic, strong) UIButton *reverseButton;
@property (nonatomic, strong) UICollectionView *quickGrid;

@property (nonatomic, assign) NSInteger sortMode;
@property (nonatomic, assign) BOOL sortAscending;
@property (nonatomic, assign) CGFloat headerHeight;

// Pestana de listas: buscador, tarjeta "Crear lista desde carpeta" y FAB.
@property (nonatomic, strong) UIView *playlistHeaderContainer;
@property (nonatomic, strong) UITextField *playlistSearchField;
@property (nonatomic, copy) NSString *playlistSearchQuery;
@property (nonatomic, strong) UIButton *createPlaylistFAB;

@end

@implementation OTLibraryViewController

- (instancetype)init
{
    self = [super init];
    if (self) {
        self.screenTitle = @"Biblioteca";
        _tab = OTLibraryTabFavorites;
        _sortMode = 0;
        _sortAscending = NO;
    }
    return self;
}

- (void)viewDidLoad
{
    [super viewDidLoad];

    self.topTitleLabel.hidden = YES;

    self.appBar = [[OTAppBarView alloc] initWithTitle:@"OpenTune" showsLogo:YES];
    [self.appBar addButtonWithIcon:OTIconHistory target:self action:@selector(openHistory)];
    [self.appBar addButtonWithIcon:OTIconStats target:self action:@selector(openStats)];
    [self.appBar addButtonWithIcon:OTIconBell target:self action:@selector(openNotifications)];
    [self.appBar addButtonWithIcon:OTIconPlus target:self action:@selector(createPlaylist)];
    [self.appBar addAvatarWithTarget:self action:@selector(openSettings)];
    [self.topBar addSubview:self.appBar];

    self.chipsView = [[OTChipsView alloc] initWithFrame:CGRectZero];
    [self.chipsView setTitles:@[@"Favoritos", @"Descargas", @"Listas", @"Historial", @"Mi top"]
                        icons:@[@(OTIconHeart), @(OTIconDownload), @(OTIconPlaylist),
                                @(OTIconHistory), @(OTIconTrending)]
                selectedIndex:self.tab];
    __weak typeof(self) weakSelf = self;
    self.chipsView.onSelect = ^(NSInteger index) {
        [weakSelf selectTab:(OTLibraryTab)index];
    };
    [self.view addSubview:self.chipsView];

    [self buildHeader];
    [self buildPlaylistHeader];
    [self buildNewPlaylistFAB];

    self.rightButton.hidden = YES;

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(libraryChanged)
                                                 name:@"OTLibraryDidChangeNotification"
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(selectTabFromNotification:)
                                                 name:OTLibrarySelectTabNotification
                                               object:nil];

    [self reloadContent];
}

- (void)viewWillAppear:(BOOL)animated
{
    [super viewWillAppear:animated];
    [self reloadContent];
}

- (void)viewDidLayoutSubviews
{
    [super viewDidLayoutSubviews];
    CGFloat width = self.view.bounds.size.width;
    CGFloat top = self.topLayoutGuide.length;
    self.appBar.frame = self.topBar.bounds;
    self.chipsView.frame = CGRectMake(0, top + 60.0, width, 48.0);
    CGFloat tableY = top + 108.0;
    self.tableView.frame = CGRectMake(0, tableY, width, self.view.bounds.size.height - tableY);
    self.emptyView.frame = CGRectMake(0, tableY, width, self.view.bounds.size.height - tableY - 80.0);
    self.spinner.center = CGPointMake(width / 2.0, self.view.bounds.size.height / 2.0);
    [self layoutHeaderForWidth:width];
    UIView *currentHeader = (self.tab == OTLibraryTabPlaylists) ? self.playlistHeaderContainer : self.headerContainer;
    CGFloat headerH = currentHeader.frame.size.height;
    self.emptyView.frame = CGRectMake(0, tableY + headerH, width,
                                      MAX(120.0, self.view.bounds.size.height - tableY - headerH - OTBottomInset()));
    if (self.tab == OTLibraryTabPlaylists) {
        self.emptyView.hidden = (self.sections.count > 0);
    }
    self.createPlaylistFAB.hidden = (self.tab != OTLibraryTabPlaylists);
    if (!self.createPlaylistFAB.hidden) {
        CGFloat fabWidth = 176.0;
        self.createPlaylistFAB.frame = CGRectMake(width - 20.0 - fabWidth,
                                               self.view.bounds.size.height - OTBottomInset() - 52.0 - 10.0,
                                               fabWidth, 52.0);
    }
}

- (void)dealloc
{
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

#pragma mark - Cabecera (orden + tarjetas rapidas)

- (void)buildPlaylistHeader
{
    self.playlistHeaderContainer = [[UIView alloc] initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, 166.0)];
    self.playlistHeaderContainer.backgroundColor = [OTTheme background];

    UIView *searchBackground = [[UIView alloc] initWithFrame:CGRectZero];
    searchBackground.backgroundColor = [OTTheme surfaceContainer];
    searchBackground.layer.cornerRadius = 23.0;
    searchBackground.layer.borderWidth = 1.0;
    searchBackground.layer.borderColor = [OTTheme cardBorder].CGColor;
    searchBackground.tag = 10;
    [self.playlistHeaderContainer addSubview:searchBackground];

    UIImageView *searchIcon = [[UIImageView alloc] initWithFrame:CGRectMake(16.0, 12.0, 20.0, 20.0)];
    searchIcon.image = [OTTheme icon:OTIconSearch size:20];
    searchIcon.tintColor = [OTTheme secondaryText];
    searchIcon.contentMode = UIViewContentModeScaleAspectFit;
    [searchBackground addSubview:searchIcon];

    self.playlistSearchField = [[UITextField alloc] initWithFrame:CGRectZero];
    self.playlistSearchField.font = [OTTheme bodyLarge];
    self.playlistSearchField.textColor = [OTTheme text];
    self.playlistSearchField.tintColor = [OTTheme primary];
    self.playlistSearchField.attributedPlaceholder =
        [[NSAttributedString alloc] initWithString:@"Buscar en tus listas"
                                        attributes:@{NSForegroundColorAttributeName: [OTTheme outline]}];
    self.playlistSearchField.returnKeyType = UIReturnKeySearch;
    self.playlistSearchField.clearButtonMode = UITextFieldViewModeWhileEditing;
    self.playlistSearchField.autocorrectionType = UITextAutocorrectionTypeNo;
    self.playlistSearchField.autocapitalizationType = UITextAutocapitalizationTypeNone;
    [self.playlistSearchField addTarget:self action:@selector(playlistSearchChanged:)
                       forControlEvents:UIControlEventEditingChanged];
    self.playlistSearchField.tag = 11;
    [searchBackground addSubview:self.playlistSearchField];

    UIControl *folderCard = [[UIControl alloc] initWithFrame:CGRectZero];
    folderCard.backgroundColor = [OTTheme surface];
    folderCard.layer.cornerRadius = 22.0;
    folderCard.layer.borderWidth = 1.0;
    folderCard.layer.borderColor = [OTTheme cardBorder].CGColor;
    folderCard.tag = 20;
    [folderCard addTarget:self action:@selector(createPlaylistFromFolder) forControlEvents:UIControlEventTouchUpInside];
    [self.playlistHeaderContainer addSubview:folderCard];

    UIView *folderIconCircle = [[UIView alloc] initWithFrame:CGRectMake(16.0, 20.0, 48.0, 48.0)];
    folderIconCircle.backgroundColor = [OTTheme primaryContainer];
    folderIconCircle.layer.cornerRadius = 24.0;
    folderIconCircle.userInteractionEnabled = NO;
    [folderCard addSubview:folderIconCircle];

    UIImageView *folderIcon = [[UIImageView alloc] initWithFrame:CGRectMake(12.0, 12.0, 24.0, 24.0)];
    folderIcon.image = [OTTheme icon:OTIconFolder size:24];
    folderIcon.tintColor = [OTTheme primary];
    folderIcon.contentMode = UIViewContentModeScaleAspectFit;
    [folderIconCircle addSubview:folderIcon];

    UILabel *folderTitle = [[UILabel alloc] initWithFrame:CGRectZero];
    folderTitle.font = [OTTheme titleMedium];
    folderTitle.textColor = [OTTheme text];
    folderTitle.text = @"Crear lista desde carpeta";
    folderTitle.tag = 21;
    [folderCard addSubview:folderTitle];

    UILabel *folderSubtitle = [[UILabel alloc] initWithFrame:CGRectZero];
    folderSubtitle.font = [OTTheme bodySmall];
    folderSubtitle.textColor = [OTTheme secondaryText];
    folderSubtitle.text = @"Elige una carpeta del iPad y añade toda su música";
    folderSubtitle.numberOfLines = 2;
    folderSubtitle.tag = 22;
    [folderCard addSubview:folderSubtitle];

    UIImageView *chevron = [[UIImageView alloc] initWithFrame:CGRectZero];
    chevron.image = [OTTheme icon:OTIconChevronRight size:20];
    chevron.tintColor = [OTTheme outline];
    chevron.contentMode = UIViewContentModeScaleAspectFit;
    chevron.tag = 23;
    [folderCard addSubview:chevron];
}

- (void)buildNewPlaylistFAB
{
    self.createPlaylistFAB = [UIButton buttonWithType:UIButtonTypeCustom];
    self.createPlaylistFAB.backgroundColor = [OTTheme primary];
    self.createPlaylistFAB.layer.cornerRadius = 26.0;
    self.createPlaylistFAB.layer.shadowColor = [UIColor blackColor].CGColor;
    self.createPlaylistFAB.layer.shadowOpacity = 0.35;
    self.createPlaylistFAB.layer.shadowRadius = 10.0;
    self.createPlaylistFAB.layer.shadowOffset = CGSizeMake(0, 5);
    [self.createPlaylistFAB setImage:[OTTheme icon:OTIconPlus size:20] forState:UIControlStateNormal];
    [self.createPlaylistFAB setTitle:@"Nueva lista" forState:UIControlStateNormal];
    self.createPlaylistFAB.tintColor = [OTTheme onPrimary];
    [self.createPlaylistFAB setTitleColor:[OTTheme onPrimary] forState:UIControlStateNormal];
    self.createPlaylistFAB.titleLabel.font = [OTTheme titleSmall];
    self.createPlaylistFAB.imageEdgeInsets = UIEdgeInsetsMake(0, -4, 0, 4);
    self.createPlaylistFAB.titleEdgeInsets = UIEdgeInsetsMake(0, 6, 0, -6);
    self.createPlaylistFAB.hidden = YES;
    [self.createPlaylistFAB addTarget:self action:@selector(createPlaylist) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.createPlaylistFAB];
}

- (void)buildHeader
{
    self.headerContainer = [[UIView alloc] initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, 300.0)];
    self.headerContainer.backgroundColor = [OTTheme background];

    self.sortCard = [[UIView alloc] initWithFrame:CGRectZero];
    [OTTheme styleCard:self.sortCard radius:18.0];
    [self.headerContainer addSubview:self.sortCard];

    self.sortLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    self.sortLabel.font = [OTTheme titleMedium];
    self.sortLabel.textColor = [OTTheme primary];
    self.sortLabel.text = @"Fecha añadida";
    [self.sortCard addSubview:self.sortLabel];

    UIImageView *sortIcon = [[UIImageView alloc] initWithFrame:CGRectZero];
    sortIcon.image = [OTTheme icon:OTIconChevronDown size:18];
    sortIcon.tintColor = [OTTheme primary];
    sortIcon.tag = 2;
    sortIcon.contentMode = UIViewContentModeScaleAspectFit;
    [self.sortCard addSubview:sortIcon];

    self.reverseButton = [OTTheme iconButton:OTIconLock size:20
                                       color:[OTTheme secondaryText]
                                      target:self
                                      action:@selector(toggleSortDirection)];
    [self.sortCard addSubview:self.reverseButton];

    UIControl *sortTap = [[UIControl alloc] initWithFrame:CGRectZero];
    sortTap.tag = 3;
    [sortTap addTarget:self action:@selector(showSortOptions) forControlEvents:UIControlEventTouchUpInside];
    [self.sortCard addSubview:sortTap];

    UICollectionViewFlowLayout *layout = [[UICollectionViewFlowLayout alloc] init];
    layout.scrollDirection = UICollectionViewScrollDirectionVertical;
    layout.minimumLineSpacing = 12.0;
    layout.minimumInteritemSpacing = 12.0;
    layout.sectionInset = UIEdgeInsetsMake(0, 16, 0, 16);
    self.quickGrid = [[UICollectionView alloc] initWithFrame:CGRectZero collectionViewLayout:layout];
    self.quickGrid.backgroundColor = [OTTheme background];
    self.quickGrid.scrollEnabled = NO;
    self.quickGrid.dataSource = self;
    self.quickGrid.delegate = self;
    [self.quickGrid registerClass:[OTQuickCardCell class] forCellWithReuseIdentifier:@"OTQuickCardCell"];
    [self.headerContainer addSubview:self.quickGrid];

    self.tableHeaderView = self.headerContainer;
}

- (void)layoutHeaderForWidth:(CGFloat)width
{
    CGFloat side = 16.0;
    CGFloat sortHeight = 58.0;
    CGFloat gridWidth = width - side * 2.0;
    CGFloat itemWidth = (gridWidth - 12.0) / 2.0;
    CGFloat itemHeight = 124.0;
    CGFloat gridHeight = itemHeight * 2.0 + 12.0;
    CGFloat height = 12.0 + sortHeight + 14.0 + gridHeight + 8.0;

    self.sortCard.frame = CGRectMake(side, 12.0, gridWidth, sortHeight);
    self.sortLabel.frame = CGRectMake(20.0, 0, gridWidth - 140.0, sortHeight);
    UIImageView *sortIcon = (UIImageView *)[self.sortCard viewWithTag:2];
    CGSize labelSize = [self.sortLabel sizeThatFits:CGSizeMake(gridWidth - 140.0, sortHeight)];
    sortIcon.frame = CGRectMake(20.0 + labelSize.width + 8.0, (sortHeight - 18.0) / 2.0, 18.0, 18.0);
    self.reverseButton.frame = CGRectMake(gridWidth - 52.0, 7.0, 44.0, 44.0);
    UIControl *sortTap = (UIControl *)[self.sortCard viewWithTag:3];
    sortTap.frame = CGRectMake(0, 0, gridWidth - 60.0, sortHeight);

    self.quickGrid.frame = CGRectMake(side, 12.0 + sortHeight + 14.0, gridWidth, gridHeight);
    UICollectionViewFlowLayout *layout = (UICollectionViewFlowLayout *)self.quickGrid.collectionViewLayout;
    layout.itemSize = CGSizeMake(itemWidth, itemHeight);
    [layout invalidateLayout];

    if (self.tab == OTLibraryTabPlaylists) {
        UIView *searchBackground = [self.playlistHeaderContainer viewWithTag:10];
        searchBackground.frame = CGRectMake(16.0, 10.0, width - 32.0, 46.0);
        self.playlistSearchField.frame = CGRectMake(48.0, 0, width - 32.0 - 48.0 - 42.0, 46.0);
        UIView *folderCard = [self.playlistHeaderContainer viewWithTag:20];
        folderCard.frame = CGRectMake(16.0, 68.0, width - 32.0, 88.0);
        UIView *folderTitle = [folderCard viewWithTag:21];
        UIView *folderSubtitle = [folderCard viewWithTag:22];
        UIView *chevron = [folderCard viewWithTag:23];
        folderTitle.frame = CGRectMake(78.0, 18.0, width - 32.0 - 78.0 - 52.0, 24.0);
        folderSubtitle.frame = CGRectMake(78.0, 43.0, width - 32.0 - 78.0 - 52.0, 34.0);
        chevron.frame = CGRectMake(width - 32.0 - 36.0, 34.0, 20.0, 20.0);
        height = 168.0;
        if (self.tableView.tableHeaderView != self.playlistHeaderContainer || fabs(height - self.headerHeight) > 0.5) {
            self.headerHeight = height;
            CGRect frame = self.playlistHeaderContainer.frame;
            frame.size.width = width;
            frame.size.height = height;
            self.playlistHeaderContainer.frame = frame;
            self.tableView.tableHeaderView = self.playlistHeaderContainer;
        }
        return;
    }
    if (self.tableView.tableHeaderView != self.headerContainer || fabs(height - self.headerHeight) > 0.5) {
        self.headerHeight = height;
        CGRect frame = self.headerContainer.frame;
        frame.size.width = width;
        frame.size.height = height;
        self.headerContainer.frame = frame;
        self.tableView.tableHeaderView = self.headerContainer;
    }
}

#pragma mark - Pestanas

- (void)libraryChanged
{
    [self reloadContent];
}

- (void)selectTabFromNotification:(NSNotification *)notification
{
    NSInteger index = [notification.userInfo[@"index"] integerValue];
    if (index < 0 || index > 4) {
        return;
    }
    [self.chipsView selectIndex:index animated:YES];
    [self selectTab:(OTLibraryTab)index];
}

- (void)selectTab:(OTLibraryTab)tab
{
    if (tab == self.tab) {
        return;
    }
    [self.view endEditing:YES];
    self.tab = tab;
    self.headerHeight = -1.0;
    [self reloadContent];
    [self.view setNeedsLayout];
}

- (void)updateBottomInset
{
    [super updateBottomInset];
    if (self.isViewLoaded && self.tab == OTLibraryTabPlaylists) {
        UIEdgeInsets inset = UIEdgeInsetsMake(0, 0, OTBottomInset() + 74.0, 0);
        self.tableView.contentInset = inset;
        self.tableView.scrollIndicatorInsets = inset;
    }
}

- (void)playlistSearchChanged:(UITextField *)textField
{
    self.playlistSearchQuery = textField.text;
    [self reloadContent];
}

#pragma mark - Contenido

- (NSArray<OTItem *> *)sortedItems:(NSArray<OTItem *> *)items
{
    NSMutableArray *result = [items mutableCopy];
    if (self.sortMode == 1) {
        [result sortUsingComparator:^NSComparisonResult(OTItem *a, OTItem *b) {
            return [a.title localizedCaseInsensitiveCompare:b.title];
        }];
    } else if (self.sortMode == 2) {
        [result sortUsingComparator:^NSComparisonResult(OTItem *a, OTItem *b) {
            return [[a displaySubtitle] localizedCaseInsensitiveCompare:[b displaySubtitle]];
        }];
    }
    if (self.sortAscending) {
        return [[result reverseObjectEnumerator] allObjects];
    }
    return result;
}

- (void)loadContent
{
    OTStore *store = [OTStore sharedStore];
    NSMutableArray<OTSection *> *sections = [NSMutableArray array];
    NSString *emptyTitle = nil;
    NSString *emptySubtitle = nil;
    OTIcon emptyIcon = OTIconHeart;

    switch (self.tab) {
        case OTLibraryTabFavorites: {
            NSArray<OTItem *> *items = [self sortedItems:[store favoriteItems]];
            if (items.count > 0) {
                [sections addObject:[OTSection sectionWithTitle:@"Canciones que te gustan"
                                                          items:items
                                                          style:OTSectionStyleList]];
            } else {
                emptyTitle = @"Aún no hay favoritos";
                emptySubtitle = @"Toca el corazón de una canción para guardarla aquí.";
                emptyIcon = OTIconHeart;
            }
            break;
        }
        case OTLibraryTabDownloads: {
            NSArray<OTItem *> *items = [self sortedItems:[store downloadedItems]];
            if (items.count > 0) {
                NSString *title = [NSString stringWithFormat:@"Descargas · %@",
                                   [OTTheme formatBytes:[store downloadsSize]]];
                [sections addObject:[OTSection sectionWithTitle:title
                                                          items:items
                                                          style:OTSectionStyleList]];
            } else {
                emptyTitle = @"Sin descargas";
                emptySubtitle = @"Las canciones que descargues aparecerán aquí.";
                emptyIcon = OTIconDownload;
            }
            break;
        }
        case OTLibraryTabPlaylists: {
            NSArray<OTPlaylist *> *playlists = [store playlists];
            NSString *query = [self.playlistSearchQuery stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
            NSMutableArray<OTItem *> *items = [NSMutableArray array];
            for (OTPlaylist *playlist in playlists) {
                if (query.length > 0) {
                    NSMutableString *haystack = [NSMutableString stringWithString:playlist.name ?: @""];
                    for (OTItem *track in playlist.items) {
                        if (track.title) [haystack appendFormat:@" %@", track.title];
                        if (track.artistsText) [haystack appendFormat:@" %@", track.artistsText];
                        if (track.albumText) [haystack appendFormat:@" %@", track.albumText];
                    }
                    if ([haystack rangeOfString:query options:NSCaseInsensitiveSearch].location == NSNotFound) {
                        continue;
                    }
                }
                OTItem *item = [[OTItem alloc] init];
                item.itemId = playlist.playlistId;
                item.browseId = playlist.playlistId;
                item.playlistId = playlist.playlistId;
                item.title = playlist.name;
                NSUInteger downloadedCount = 0;
                for (OTItem *track in playlist.items) {
                    if ([store isDownloaded:track]) {
                        downloadedCount++;
                    }
                }
                NSString *countText = [NSString stringWithFormat:@"%lu %@",
                                       (unsigned long)playlist.items.count,
                                       playlist.items.count == 1 ? @"canción" : @"canciones"];
                if (playlist.autoDownload && playlist.items.count > 0 && downloadedCount > 0) {
                    countText = [NSString stringWithFormat:@"%@ · %lu %@", countText,
                                 (unsigned long)downloadedCount,
                                 downloadedCount == 1 ? @"descargada" : @"descargadas"];
                }
                item.subtitle = countText;
                item.type = OTItemTypePlaylist;
                NSMutableArray *urls = [NSMutableArray array];
                for (OTItem *track in playlist.items) {
                    if (track.thumbnailURL.length > 0) {
                        [urls addObject:track.thumbnailURL];
                    }
                    if (urls.count >= 4) {
                        break;
                    }
                }
                item.mosaicURLs = urls;
                if (playlist.items.count > 0) {
                    item.thumbnailURL = playlist.items.firstObject.thumbnailURL;
                }
                [items addObject:item];
            }
            if (items.count > 0) {
                NSString *sectionTitle = query.length > 0
                    ? [NSString stringWithFormat:@"Tus listas · %lu", (unsigned long)items.count]
                    : @"Tus listas";
                [sections addObject:[OTSection sectionWithTitle:sectionTitle
                                                          items:items
                                                          style:OTSectionStyleList]];
            } else if (playlists.count > 0 && query.length > 0) {
                emptyTitle = @"Sin resultados";
                emptySubtitle = @"Ninguna lista coincide con esa búsqueda.";
                emptyIcon = OTIconSearch;
            } else {
                emptyTitle = @"Sin listas de reproducción";
                emptySubtitle = @"Crea una lista desde una carpeta del iPad o con el botón Nueva lista.";
                emptyIcon = OTIconPlaylist;
            }
            break;
        }
        case OTLibraryTabHistory: {
            NSArray<OTItem *> *items = [self sortedItems:[store historyItems]];
            if (items.count > 0) {
                [sections addObject:[OTSection sectionWithTitle:@"Escuchado recientemente"
                                                          items:items
                                                          style:OTSectionStyleList]];
            } else {
                emptyTitle = @"Sin historial";
                emptySubtitle = @"Las canciones que escuches aparecerán aquí.";
                emptyIcon = OTIconClock;
            }
            break;
        }
        case OTLibraryTabStats: {
            NSArray<NSDictionary *> *top = [store topItems:20];
            NSMutableArray<OTItem *> *items = [NSMutableArray array];
            for (NSDictionary *entry in top) {
                OTItem *item = [[OTItem alloc] init];
                item.itemId = OTSafeString(entry[@"itemId"]);
                item.title = OTSafeString(entry[@"title"]);
                item.artistsText = OTSafeString(entry[@"artist"]);
                item.subtitle = OTSafeString(entry[@"artist"]);
                item.thumbnailURL = OTSafeString(entry[@"thumbnail"]);
                item.type = OTItemTypeSong;
                NSInteger count = [entry[@"count"] integerValue];
                item.playsText = [NSString stringWithFormat:@"%ld %@",
                                  (long)count,
                                  count == 1 ? @"reproducción" : @"reproducciones"];
                [items addObject:item];
            }
            if (items.count > 0) {
                [sections addObject:[OTSection sectionWithTitle:
                                   [NSString stringWithFormat:@"Más escuchadas · %ld reproducciones",
                                    (long)[store totalPlays]]
                                                          items:items
                                                          style:OTSectionStyleList]];
            } else {
                emptyTitle = @"Sin estadísticas";
                emptySubtitle = @"Escucha música para ver aquí tus canciones más reproducidas.";
                emptyIcon = OTIconStats;
            }
            break;
        }
    }

    [self setFeedSections:sections continuation:nil append:NO];

    if (sections.count == 0) {
        self.emptyView.hidden = NO;
        [self.emptyView configureWithIcon:emptyIcon
                                    title:emptyTitle
                                 subtitle:emptySubtitle
                              actionTitle:nil
                                   action:nil];
    } else {
        self.emptyView.hidden = YES;
    }
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    UITableViewCell *cell = [super tableView:tableView cellForRowAtIndexPath:indexPath];
    OTSection *section = self.sections[indexPath.section];
    if (section.style == OTSectionStyleList) {
        OTItem *item = section.items[indexPath.row];
        if (item.playsText.length > 0 && [cell isKindOfClass:[OTItemCell class]]) {
            OTItemCell *itemCell = (OTItemCell *)cell;
            itemCell.subtitleLabel.text = item.playsText;
        }
        if (self.tab == OTLibraryTabPlaylists && [cell isKindOfClass:[OTItemCell class]]) {
            OTItemCell *itemCell = (OTItemCell *)cell;
            itemCell.moreButton.hidden = YES;
            itemCell.moreHandler = nil;
        }
    }
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    if (self.tab != OTLibraryTabPlaylists) {
        [super tableView:tableView didSelectRowAtIndexPath:indexPath];
        return;
    }
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section >= (NSInteger)self.sections.count) {
        return;
    }
    OTSection *section = self.sections[indexPath.section];
    if (indexPath.row >= (NSInteger)section.items.count) {
        return;
    }
    OTItem *item = section.items[indexPath.row];
    NSString *playlistId = item.playlistId.length > 0 ? item.playlistId : item.itemId;
    OTPlaylist *playlist = [[OTStore sharedStore] playlistWithId:playlistId];
    if (!playlist) {
        [OTTheme showToast:@"La lista ya no existe" inView:self.view];
        [self reloadContent];
        return;
    }
    OTPlaylistDetailViewController *detail = [[OTPlaylistDetailViewController alloc] init];
    detail.playlistId = playlistId;
    [self.navigationController pushViewController:detail animated:YES];
}

#pragma mark - Tarjetas rapidas

- (NSInteger)collectionView:(UICollectionView *)collectionView numberOfItemsInSection:(NSInteger)section
{
    return 4;
}

- (UICollectionViewCell *)collectionView:(UICollectionView *)collectionView
                  cellForItemAtIndexPath:(NSIndexPath *)indexPath
{
    OTQuickCardCell *cell = [collectionView dequeueReusableCellWithReuseIdentifier:@"OTQuickCardCell"
                                                                     forIndexPath:indexPath];
    NSArray *titles = @[@"Favorito", @"Descargado", @"En caché", @"Mi top 50"];
    NSArray *icons = @[@(OTIconHeart), @(OTIconDone), @(OTIconSync), @(OTIconTrending)];
    NSArray *tints = @[[OTTheme primary], [OTTheme secondary], [OTTheme tertiary], [OTTheme error]];
    [cell configureWithTitle:titles[indexPath.item]
                        icon:[icons[indexPath.item] integerValue]
                        tint:tints[indexPath.item]];
    return cell;
}

- (void)collectionView:(UICollectionView *)collectionView didSelectItemAtIndexPath:(NSIndexPath *)indexPath
{
    NSArray *targets = @[@(OTLibraryTabFavorites), @(OTLibraryTabDownloads),
                         @(OTLibraryTabDownloads), @(OTLibraryTabStats)];
    NSInteger index = [targets[indexPath.item] integerValue];
    [self.chipsView selectIndex:index animated:YES];
    [self selectTab:(OTLibraryTab)index];
}

#pragma mark - Orden

- (void)showSortOptions
{
    NSArray *names = @[@"Fecha añadida", @"Título", @"Artista"];
    __weak typeof(self) weakSelf = self;
    NSMutableArray<OTSheetAction *> *actions = [NSMutableArray array];
    for (NSInteger i = 0; i < (NSInteger)names.count; i++) {
        OTSheetAction *action = [OTSheetAction actionWithTitle:names[i]
                                                          icon:OTIconSort
                                                       handler:^{
            weakSelf.sortMode = i;
            weakSelf.sortLabel.text = names[i];
            [weakSelf reloadContent];
        }];
        action.selected = (i == self.sortMode);
        [actions addObject:action];
    }
    [actions addObject:[OTSheetAction actionWithTitle:@"Cancelar" icon:OTIconClose handler:nil]];
    OTSheetViewController *sheet = [OTSheetViewController sheetWithTitle:@"Ordenar por"
                                                                subtitle:nil
                                                                 actions:actions];
    [sheet presentFrom:self];
}

- (void)toggleSortDirection
{
    self.sortAscending = !self.sortAscending;
    [OTTheme showToast:(self.sortAscending ? @"Orden ascendente" : @"Orden descendente") inView:self.view];
    [self reloadContent];
}

#pragma mark - Edicion

- (BOOL)tableView:(UITableView *)tableView canEditRowAtIndexPath:(NSIndexPath *)indexPath
{
    if (self.tab == OTLibraryTabFavorites ||
        self.tab == OTLibraryTabDownloads ||
        self.tab == OTLibraryTabPlaylists) {
        return YES;
    }
    return NO;
}

- (void)tableView:(UITableView *)tableView commitEditingStyle:(UITableViewCellEditingStyle)editingStyle forRowAtIndexPath:(NSIndexPath *)indexPath
{
    if (editingStyle != UITableViewCellEditingStyleDelete) {
        return;
    }
    OTSection *section = self.sections[indexPath.section];
    OTItem *item = section.items[indexPath.row];
    OTStore *store = [OTStore sharedStore];
    if (self.tab == OTLibraryTabFavorites) {
        [store toggleFavorite:item];
    } else if (self.tab == OTLibraryTabDownloads) {
        [store removeDownloadForItem:item];
    } else if (self.tab == OTLibraryTabPlaylists) {
        [store deletePlaylistWithId:item.playlistId];
    }
    [self reloadContent];
}

#pragma mark - Acciones

- (void)createPlaylist
{
    OTNewPlaylistViewController *controller = [[OTNewPlaylistViewController alloc] init];
    [self.navigationController pushViewController:controller animated:YES];
}

- (void)createPlaylistFromFolder
{
    OTDiskBrowserViewController *browser = [[OTDiskBrowserViewController alloc] init];
    browser.picksFolderForNewPlaylist = YES;
    __weak typeof(self) weakSelf = self;
    browser.onFolderChosen = ^(NSString *directory) {
        [weakSelf buildPlaylistFromDirectory:directory];
    };
    [self.navigationController pushViewController:browser animated:YES];
}

- (void)buildPlaylistFromDirectory:(NSString *)directory
{
    if (directory.length == 0) {
        return;
    }
    NSString *name = [[directory lastPathComponent] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (name.length == 0) {
        name = @"Lista local";
    }
    OTStore *store = [OTStore sharedStore];
    OTPlaylist *playlist = [store createPlaylistNamed:name];
    playlist.autoDownload = NO;
    [store savePlaylist:playlist];
    NSString *playlistId = playlist.playlistId;
    [OTTheme showToast:@"Creando lista desde la carpeta…" inView:self.view];
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NSArray<NSString *> *files = [OTLocalMedia audioFilesInDirectory:directory recursive:YES limit:2000];
        if (files.count == 0) {
            dispatch_async(dispatch_get_main_queue(), ^{
                [weakSelf finishFolderPlaylistWithId:playlistId added:0 directory:directory];
            });
            return;
        }
        [OTLocalMedia loadItemsForPaths:files completion:^(NSArray<OTItem *> *items) {
            NSInteger added = [[OTStore sharedStore] addItems:items toPlaylistWithId:playlistId];
            [weakSelf finishFolderPlaylistWithId:playlistId added:added directory:directory];
        }];
    });
}

- (void)finishFolderPlaylistWithId:(NSString *)playlistId added:(NSInteger)added directory:(NSString *)directory
{
    UINavigationController *nav = self.navigationController;
    if (added <= 0) {
        [[OTStore sharedStore] deletePlaylistWithId:playlistId];
        [nav popViewControllerAnimated:YES];
        [OTTheme showToast:@"No se encontraron archivos de audio en esa carpeta" inView:self.view];
        return;
    }
    [[NSNotificationCenter defaultCenter] postNotificationName:@"OTLibraryDidChangeNotification" object:nil];
    OTPlaylistDetailViewController *detail = [[OTPlaylistDetailViewController alloc] init];
    detail.playlistId = playlistId;
    NSMutableArray *stack = [NSMutableArray array];
    for (UIViewController *controller in nav.viewControllers) {
        [stack addObject:controller];
        if (controller == self) {
            break;
        }
    }
    if (stack.lastObject != self) {
        [stack addObject:self];
    }
    [stack addObject:detail];
    [nav setViewControllers:stack animated:YES];
    NSString *message = added == 1
        ? @"Lista creada con 1 canción de la carpeta"
        : [NSString stringWithFormat:@"Lista creada con %ld canciones de la carpeta", (long)added];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        if (detail.isViewLoaded) {
            [OTTheme showToast:message inView:detail.view];
        }
    });
}

- (void)openHistory
{
    [self.chipsView selectIndex:3 animated:YES];
    [self selectTab:OTLibraryTabHistory];
}

- (void)openStats
{
    [self.chipsView selectIndex:4 animated:YES];
    [self selectTab:OTLibraryTabStats];
}

- (void)openNotifications
{
    [OTTheme showToast:@"No tienes notificaciones nuevas" inView:self.view];
}

- (void)openSettings
{
    OTSettingsViewController *settings = [[OTSettingsViewController alloc] init];
    [self.navigationController pushViewController:settings animated:YES];
}

@end
