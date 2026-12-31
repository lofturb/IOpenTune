//
//  OTAddMusicViewController.m
//  OpenTune 9
//

#import "OTAddMusicViewController.h"
#import "OTTheme.h"
#import "OTStore.h"
#import "OTInnertube.h"
#import "OTDownloads.h"
#import "OTComponents.h"
#import "OTRootViewController.h"
#import "OTCollectionViewController.h"

@interface OTAddMusicCell : UITableViewCell

@property (nonatomic, strong) UIView *cardView;
@property (nonatomic, strong) OTImageView *artworkView;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *subtitleLabel;
@property (nonatomic, strong) UIImageView *checkView;
@property (nonatomic, strong) UILabel *kindLabel;
@property (nonatomic, copy) NSString *itemId;
@property (nonatomic, assign) BOOL selectable;
@property (nonatomic, assign, getter=isChosen) BOOL chosen;

- (void)configureWithItem:(OTItem *)item chosen:(BOOL)chosen;

@end

@implementation OTAddMusicCell

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier
{
    self = [super initWithStyle:style reuseIdentifier:reuseIdentifier];
    if (self) {
        self.backgroundColor = [OTTheme background];
        self.contentView.backgroundColor = [OTTheme background];
        self.selectionStyle = UITableViewCellSelectionStyleNone;

        _cardView = [[UIView alloc] initWithFrame:CGRectZero];
        _cardView.backgroundColor = [OTTheme surface];
        _cardView.layer.cornerRadius = 18.0;
        _cardView.layer.borderWidth = 1.0;
        _cardView.layer.borderColor = [OTTheme cardBorder].CGColor;
        [self.contentView addSubview:_cardView];

        _artworkView = [[OTImageView alloc] initWithFrame:CGRectZero];
        _artworkView.layer.cornerRadius = 10.0;
        _artworkView.clipsToBounds = YES;
        [_cardView addSubview:_artworkView];

        _titleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _titleLabel.font = [OTTheme titleSmall];
        _titleLabel.textColor = [OTTheme text];
        _titleLabel.numberOfLines = 1;
        [_cardView addSubview:_titleLabel];

        _subtitleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _subtitleLabel.font = [OTTheme bodySmall];
        _subtitleLabel.textColor = [OTTheme secondaryText];
        _subtitleLabel.numberOfLines = 1;
        [_cardView addSubview:_subtitleLabel];

        _kindLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _kindLabel.font = [OTTheme labelSmall];
        _kindLabel.textColor = [OTTheme secondaryText];
        _kindLabel.textAlignment = NSTextAlignmentRight;
        [_cardView addSubview:_kindLabel];

        _checkView = [[UIImageView alloc] initWithFrame:CGRectZero];
        _checkView.contentMode = UIViewContentModeScaleAspectFit;
        _checkView.layer.cornerRadius = 14.0;
        _checkView.layer.borderWidth = 2.0;
        _checkView.clipsToBounds = YES;
        [_cardView addSubview:_checkView];
    }
    return self;
}

- (void)layoutSubviews
{
    [super layoutSubviews];
    CGFloat width = self.contentView.bounds.size.width;
    CGFloat height = self.contentView.bounds.size.height;
    self.cardView.frame = CGRectMake(16.0, 5.0, width - 32.0, height - 10.0);
    CGFloat cardW = self.cardView.bounds.size.width;
    CGFloat cardH = self.cardView.bounds.size.height;
    self.artworkView.frame = CGRectMake(12.0, (cardH - 50.0) / 2.0, 50.0, 50.0);
    self.checkView.frame = CGRectMake(cardW - 42.0, (cardH - 28.0) / 2.0, 28.0, 28.0);
    CGFloat textX = 74.0;
    self.titleLabel.frame = CGRectMake(textX, 11.0, cardW - textX - 56.0, 21.0);
    self.subtitleLabel.frame = CGRectMake(textX, cardH - 31.0, cardW - textX - 100.0, 18.0);
    self.kindLabel.frame = CGRectMake(cardW - 134.0, cardH - 31.0, 82.0, 18.0);
}

- (void)configureWithItem:(OTItem *)item chosen:(BOOL)chosen
{
    self.itemId = item.itemId;
    self.selectable = item.isPlayable;
    self.chosen = chosen;

    self.titleLabel.text = item.title.length > 0 ? item.title : @"Sin título";
    NSString *subtitle = [item displaySubtitle];
    if (subtitle.length == 0) {
        subtitle = item.isPlayable ? @"OpenTune" : @"Toca para abrir";
    }
    self.subtitleLabel.text = subtitle;

    if (item.type == OTItemTypeVideo) {
        self.kindLabel.text = @"Vídeo";
    } else if (item.type == OTItemTypeAlbum) {
        self.kindLabel.text = @"Álbum";
    } else if (item.type == OTItemTypePlaylist) {
        self.kindLabel.text = @"Lista";
    } else if (item.type == OTItemTypeArtist) {
        self.kindLabel.text = @"Artista";
    } else {
        self.kindLabel.text = @"Canción";
    }

    UIImage *placeholder = [OTTheme musicPlaceholder:50];
    if (item.thumbnailURL.length > 0) {
        [self.artworkView setImageURL:item.thumbnailURL size:100.0 placeholder:placeholder];
    } else {
        [self.artworkView cancelLoading];
        self.artworkView.image = placeholder;
    }

    self.checkView.hidden = NO;
    if (!self.selectable) {
        self.checkView.backgroundColor = [UIColor clearColor];
        self.checkView.layer.borderColor = [OTTheme outline].CGColor;
        self.checkView.image = [OTTheme icon:OTIconChevronRight size:16 weight:2.2];
        self.checkView.tintColor = [OTTheme outline];
        self.cardView.layer.borderColor = [OTTheme cardBorder].CGColor;
        self.cardView.backgroundColor = [OTTheme surface];
    } else if (chosen) {
        self.checkView.backgroundColor = [OTTheme primary];
        self.checkView.layer.borderColor = [OTTheme primary].CGColor;
        self.checkView.image = [OTTheme icon:OTIconCheck size:16 weight:2.4];
        self.checkView.tintColor = [OTTheme onPrimary];
        self.cardView.layer.borderColor = [OTTheme primary].CGColor;
        self.cardView.backgroundColor = [OTTheme surfaceHigh];
    } else {
        self.checkView.backgroundColor = [UIColor clearColor];
        self.checkView.layer.borderColor = [OTTheme outline].CGColor;
        self.checkView.image = nil;
        self.cardView.layer.borderColor = [OTTheme cardBorder].CGColor;
        self.cardView.backgroundColor = [OTTheme surface];
    }
}

@end

@interface OTAddMusicViewController () <UITableViewDataSource, UITableViewDelegate, UITextFieldDelegate>

@property (nonatomic, copy) NSString *playlistId;
@property (nonatomic, strong) UIView *topBar;
@property (nonatomic, strong) UIButton *backButton;
@property (nonatomic, strong) UILabel *topTitleLabel;
@property (nonatomic, strong) UIView *searchBackground;
@property (nonatomic, strong) UITextField *searchField;
@property (nonatomic, strong) OTChipsView *filterChips;
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UIActivityIndicatorView *spinner;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, strong) OTEmptyView *emptyView;
@property (nonatomic, strong) UIView *commitBar;
@property (nonatomic, strong) UIButton *commitButton;
@property (nonatomic, strong) UILabel *selectionLabel;

@property (nonatomic, strong) NSArray<OTItem *> *results;
@property (nonatomic, strong) NSMutableArray<OTItem *> *selectedItems;
@property (nonatomic, strong) NSMutableSet<NSString *> *selectedIds;
@property (nonatomic, copy) NSString *query;
@property (nonatomic, assign) OTSearchFilter filter;
@property (nonatomic, assign) NSInteger searchGeneration;
@property (nonatomic, assign) BOOL loading;
@property (nonatomic, assign) BOOL hasSearched;
@property (nonatomic, strong) NSTimer *searchTimer;

@end

@implementation OTAddMusicViewController

- (instancetype)init
{
    self = [super init];
    if (self) {
        _results = @[];
        _selectedItems = [NSMutableArray array];
        _selectedIds = [NSMutableSet set];
        _filter = OTSearchFilterAll;
    }
    return self;
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.view.backgroundColor = [OTTheme background];
    self.automaticallyAdjustsScrollViewInsets = NO;
    self.edgesForExtendedLayout = UIRectEdgeNone;

    [self buildTopBar];
    [self buildSearchArea];
    [self buildTable];
    [self buildCommitBar];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(updateBottomInsets)
                                                 name:OTBottomInsetDidChangeNotification
                                               object:nil];
    [self updateSelectionUI];
    [self showEmptyStateWithIcon:OTIconSearch
                           title:@"Busca en OpenTune"
                        subtitle:@"Escribe el nombre de una canción, artista o álbum para añadirlo a la lista."];
}

- (void)viewDidAppear:(BOOL)animated
{
    [super viewDidAppear:animated];
    if (self.query.length == 0 && self.results.count == 0) {
        [self.searchField becomeFirstResponder];
    }
}

- (void)dealloc
{
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [self.searchTimer invalidate];
}

- (UIStatusBarStyle)preferredStatusBarStyle
{
    return UIStatusBarStyleLightContent;
}

#pragma mark - Construccion

- (void)buildTopBar
{
    self.topBar = [[UIView alloc] initWithFrame:CGRectZero];
    self.topBar.backgroundColor = [OTTheme background];
    [self.view addSubview:self.topBar];

    self.backButton = [OTTheme iconButton:OTIconBack size:22 color:[OTTheme text]
                                   target:self action:@selector(handleBack)];
    [self.topBar addSubview:self.backButton];

    self.topTitleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    self.topTitleLabel.font = [OTTheme titleLarge];
    self.topTitleLabel.textColor = [OTTheme text];
    self.topTitleLabel.textAlignment = NSTextAlignmentCenter;
    self.topTitleLabel.text = @"Añadir música";
    [self.topBar addSubview:self.topTitleLabel];
}

- (void)buildSearchArea
{
    self.searchBackground = [[UIView alloc] initWithFrame:CGRectZero];
    self.searchBackground.backgroundColor = [OTTheme surfaceContainer];
    self.searchBackground.layer.cornerRadius = 23.0;
    self.searchBackground.layer.borderWidth = 1.0;
    self.searchBackground.layer.borderColor = [OTTheme cardBorder].CGColor;
    [self.view addSubview:self.searchBackground];

    UIImageView *searchIcon = [[UIImageView alloc] initWithFrame:CGRectMake(16.0, 12.0, 20.0, 20.0)];
    searchIcon.image = [OTTheme icon:OTIconSearch size:20];
    searchIcon.tintColor = [OTTheme secondaryText];
    searchIcon.contentMode = UIViewContentModeScaleAspectFit;
    [self.searchBackground addSubview:searchIcon];

    self.searchField = [[UITextField alloc] initWithFrame:CGRectZero];
    self.searchField.font = [OTTheme bodyLarge];
    self.searchField.textColor = [OTTheme text];
    self.searchField.tintColor = [OTTheme primary];
    self.searchField.attributedPlaceholder =
        [[NSAttributedString alloc] initWithString:@"Buscar canciones en OpenTune"
                                        attributes:@{NSForegroundColorAttributeName: [OTTheme outline]}];
    self.searchField.returnKeyType = UIReturnKeySearch;
    self.searchField.clearButtonMode = UITextFieldViewModeWhileEditing;
    self.searchField.autocorrectionType = UITextAutocorrectionTypeNo;
    self.searchField.autocapitalizationType = UITextAutocapitalizationTypeNone;
    self.searchField.delegate = self;
    [self.searchField addTarget:self action:@selector(searchTextChanged:)
               forControlEvents:UIControlEventEditingChanged];
    [self.searchBackground addSubview:self.searchField];

    self.filterChips = [[OTChipsView alloc] initWithFrame:CGRectZero];
    [self.filterChips setTitles:@[@"Todo", @"Canciones", @"Vídeos", @"Álbumes", @"Listas"]
                          icons:@[@(-1), @(OTIconMusicNote), @(OTIconVideo), @(OTIconAlbum), @(OTIconPlaylist)]
                  selectedIndex:0];
    __weak typeof(self) weakSelf = self;
    self.filterChips.onSelect = ^(NSInteger index) {
        [weakSelf filterSelected:index];
    };
    [self.view addSubview:self.filterChips];
}

- (void)buildTable
{
    self.tableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.backgroundColor = [OTTheme background];
    self.tableView.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.tableView.rowHeight = 80.0;
    self.tableView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    [self.tableView registerClass:[OTAddMusicCell class] forCellReuseIdentifier:@"OTAddMusicCell"];
    [self.view addSubview:self.tableView];

    self.spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleWhiteLarge];
    self.spinner.color = [OTTheme primary];
    self.spinner.hidesWhenStopped = YES;
    [self.view addSubview:self.spinner];

    self.statusLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    self.statusLabel.font = [OTTheme bodySmall];
    self.statusLabel.textColor = [OTTheme secondaryText];
    self.statusLabel.numberOfLines = 2;
    self.statusLabel.hidden = YES;
    [self.view addSubview:self.statusLabel];

    self.emptyView = [[OTEmptyView alloc] initWithFrame:CGRectZero];
    self.emptyView.hidden = YES;
    [self.view addSubview:self.emptyView];
}

- (void)buildCommitBar
{
    self.commitBar = [[UIView alloc] initWithFrame:CGRectZero];
    self.commitBar.backgroundColor = [OTTheme background];
    [self.view addSubview:self.commitBar];

    self.selectionLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    self.selectionLabel.font = [OTTheme labelMedium];
    self.selectionLabel.textColor = [OTTheme secondaryText];
    self.selectionLabel.textAlignment = NSTextAlignmentCenter;
    [self.commitBar addSubview:self.selectionLabel];

    self.commitButton = OTPillButton(@"Descargar y añadir canciones", OTIconDownload, YES);
    self.commitButton.layer.cornerRadius = 26.0;
    self.commitButton.titleLabel.font = [OTTheme titleMedium];
    self.commitButton.titleLabel.adjustsFontSizeToFitWidth = YES;
    self.commitButton.titleLabel.minimumScaleFactor = 0.75;
    [self.commitButton addTarget:self action:@selector(commitSelection) forControlEvents:UIControlEventTouchUpInside];
    [self.commitBar addSubview:self.commitButton];
}

#pragma mark - Disposicion

- (void)viewDidLayoutSubviews
{
    [super viewDidLayoutSubviews];
    CGFloat width = self.view.bounds.size.width;
    CGFloat height = self.view.bounds.size.height;
    CGFloat top = self.topLayoutGuide.length;
    self.topBar.frame = CGRectMake(0, 0, width, top + 56.0);
    self.backButton.frame = CGRectMake(4.0, top + 6.0, 44.0, 44.0);
    self.topTitleLabel.frame = CGRectMake(56.0, top + 6.0, width - 112.0, 44.0);

    CGFloat searchY = top + 56.0;
    self.searchBackground.frame = CGRectMake(16.0, searchY + 4.0, width - 32.0, 46.0);
    self.searchField.frame = CGRectMake(48.0, 0, width - 32.0 - 48.0 - 42.0, 46.0);
    self.filterChips.frame = CGRectMake(0, searchY + 54.0, width, 44.0);

    CGFloat commitHeight = 92.0;
    CGFloat commitY = height - OTBottomInset() - commitHeight;
    self.commitBar.frame = CGRectMake(0, commitY, width, commitHeight);
    self.selectionLabel.frame = CGRectMake(20.0, 4.0, width - 40.0, 18.0);
    self.commitButton.frame = CGRectMake(20.0, 26.0, width - 40.0, 52.0);

    CGFloat tableY = searchY + 102.0;
    self.tableView.frame = CGRectMake(0, tableY, width, commitY - tableY);
    self.spinner.center = CGPointMake(width / 2.0, tableY + (commitY - tableY) / 2.0);
    self.statusLabel.frame = CGRectMake(24.0, tableY + 10.0, width - 48.0, 36.0);
    self.emptyView.frame = CGRectMake(0, tableY, width, MAX(160.0, commitY - tableY));
    [self updateBottomInsets];
}

- (void)updateBottomInsets
{
    if (!self.isViewLoaded) {
        return;
    }
    self.tableView.contentInset = UIEdgeInsetsMake(0, 0, 8.0, 0);
    self.tableView.scrollIndicatorInsets = self.tableView.contentInset;
    [self.view setNeedsLayout];
}

#pragma mark - Busqueda

- (void)searchTextChanged:(UITextField *)textField
{
    [self.searchTimer invalidate];
    NSString *text = [textField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (text.length == 0) {
        self.query = nil;
        self.results = @[];
        self.hasSearched = NO;
        self.searchGeneration++;
        self.loading = NO;
        [self.spinner stopAnimating];
        self.statusLabel.hidden = YES;
        [self.tableView reloadData];
        [self showEmptyStateWithIcon:OTIconSearch
                               title:@"Busca en OpenTune"
                            subtitle:@"Escribe el nombre de una canción, artista o álbum para añadirlo a la lista."];
        return;
    }
    __weak typeof(self) weakSelf = self;
    self.searchTimer = [NSTimer scheduledTimerWithTimeInterval:0.45
                                                        target:weakSelf
                                                      selector:@selector(searchTimerFired:)
                                                      userInfo:nil
                                                       repeats:NO];
}

- (void)searchTimerFired:(NSTimer *)timer
{
    NSString *text = [self.searchField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (text.length > 0) {
        [self performSearchWithQuery:text];
    }
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField
{
    [self.searchTimer invalidate];
    [textField resignFirstResponder];
    NSString *text = [textField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (text.length > 0) {
        [self performSearchWithQuery:text];
    }
    return YES;
}

- (void)filterSelected:(NSInteger)index
{
    NSArray *filters = @[@(OTSearchFilterAll), @(OTSearchFilterSongs), @(OTSearchFilterVideos),
                         @(OTSearchFilterAlbums), @(OTSearchFilterPlaylists)];
    if (index < 0 || index >= (NSInteger)filters.count) {
        return;
    }
    self.filter = (OTSearchFilter)[filters[index] integerValue];
    if (self.query.length > 0) {
        [self performSearchWithQuery:self.query];
    }
}

- (void)performSearchWithQuery:(NSString *)rawQuery
{
    NSString *query = [rawQuery stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (query.length == 0) {
        return;
    }
    self.query = query;
    if (![self.searchField.text isEqualToString:query]) {
        self.searchField.text = query;
    }
    [self.searchField resignFirstResponder];
    self.searchGeneration++;
    NSInteger generation = self.searchGeneration;
    self.loading = YES;
    self.hasSearched = YES;
    [self.spinner startAnimating];
    self.emptyView.hidden = YES;
    self.statusLabel.hidden = YES;
    self.statusLabel.text = [NSString stringWithFormat:@"Buscando «%@»…", query];
    [self.tableView reloadData];

    __weak typeof(self) weakSelf = self;
    [[OTInnertube shared] search:query filter:self.filter completion:^(NSArray<OTSection *> *sections, NSString *continuation, NSError *error) {
        (void)continuation;
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf || strongSelf.searchGeneration != generation) {
            return;
        }
        strongSelf.loading = NO;
        [strongSelf.spinner stopAnimating];
        if (error) {
            strongSelf.results = @[];
            [strongSelf.tableView reloadData];
            [strongSelf showEmptyStateWithIcon:OTIconClose
                                         title:@"No se pudo buscar"
                                      subtitle:(error.localizedDescription ?: @"Comprueba tu conexión e inténtalo de nuevo.")];
            return;
        }
        NSMutableArray<OTItem *> *items = [NSMutableArray array];
        NSMutableSet<NSString *> *seen = [NSMutableSet set];
        for (OTSection *section in sections) {
            for (OTItem *item in section.items) {
                if (item.itemId.length == 0) {
                    continue;
                }
                if ([seen containsObject:item.itemId]) {
                    continue;
                }
                [seen addObject:item.itemId];
                [items addObject:item];
            }
        }
        strongSelf.results = items;
        [strongSelf.tableView reloadData];
        if (items.count == 0) {
            [strongSelf showEmptyStateWithIcon:OTIconSearch
                                         title:@"Sin resultados"
                                      subtitle:[NSString stringWithFormat:@"No se encontró «%@». Prueba con otras palabras o cambia el filtro.", query]];
        } else {
            strongSelf.emptyView.hidden = YES;
            strongSelf.statusLabel.hidden = NO;
            NSInteger playable = 0;
            for (OTItem *item in items) {
                if (item.isPlayable) {
                    playable++;
                }
            }
            strongSelf.statusLabel.text = [NSString stringWithFormat:@"%ld resultados · %ld canciones seleccionables",
                                           (long)items.count, (long)playable];
        }
    }];
}

- (void)showEmptyStateWithIcon:(OTIcon)icon title:(NSString *)title subtitle:(NSString *)subtitle
{
    [self.emptyView configureWithIcon:icon title:title subtitle:subtitle actionTitle:nil action:nil];
    self.emptyView.hidden = NO;
}

#pragma mark - Tabla

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    return self.results.count;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath
{
    return 80.0;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    OTAddMusicCell *cell = [tableView dequeueReusableCellWithIdentifier:@"OTAddMusicCell" forIndexPath:indexPath];
    OTItem *item = self.results[indexPath.row];
    [cell configureWithItem:item chosen:[self.selectedIds containsObject:item.itemId]];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.row >= (NSInteger)self.results.count) {
        return;
    }
    OTItem *item = self.results[indexPath.row];
    if (!item.isPlayable) {
        OTCollectionViewController *controller = [[OTCollectionViewController alloc] init];
        NSString *browseId = item.browseId.length > 0 ? item.browseId : item.itemId;
        controller.browseId = browseId;
        controller.params = item.params;
        controller.playlistId = (item.type == OTItemTypePlaylist ? (item.playlistId.length > 0 ? item.playlistId : item.itemId) : nil);
        controller.collectionType = item.type;
        controller.collectionTitle = item.title;
        [self.navigationController pushViewController:controller animated:YES];
        return;
    }
    [self toggleSelectionForItem:item atIndexPath:indexPath];
}

- (void)toggleSelectionForItem:(OTItem *)item atIndexPath:(NSIndexPath *)indexPath
{
    if (item.itemId.length == 0) {
        return;
    }
    if ([self.selectedIds containsObject:item.itemId]) {
        [self.selectedIds removeObject:item.itemId];
        NSIndexSet *indexes = [self.selectedItems indexesOfObjectsPassingTest:^BOOL(OTItem *obj, NSUInteger idx, BOOL *stop) {
            return [obj.itemId isEqualToString:item.itemId];
        }];
        [self.selectedItems removeObjectsAtIndexes:indexes];
    } else {
        [self.selectedIds addObject:item.itemId];
        [self.selectedItems addObject:item];
    }
    [self.tableView reloadRowsAtIndexPaths:@[indexPath] withRowAnimation:UITableViewRowAnimationNone];
    [self updateSelectionUI];
}

#pragma mark - Seleccion y commit

- (void)updateSelectionUI
{
    NSUInteger count = self.selectedItems.count;
    if (count == 0) {
        self.selectionLabel.text = @"Selecciona canciones para añadir a la lista";
        [self.commitButton setTitle:@"Descargar y añadir canciones" forState:UIControlStateNormal];
        self.commitButton.enabled = NO;
        self.commitButton.alpha = 0.45;
    } else {
        self.selectionLabel.text = count == 1
            ? @"1 canción seleccionada"
            : [NSString stringWithFormat:@"%lu canciones seleccionadas", (unsigned long)count];
        NSString *title = count == 1
            ? @"Descargar y añadir 1 canción"
            : [NSString stringWithFormat:@"Descargar y añadir %lu canciones", (unsigned long)count];
        [self.commitButton setTitle:title forState:UIControlStateNormal];
        self.commitButton.enabled = YES;
        self.commitButton.alpha = 1.0;
    }
}

- (void)commitSelection
{
    if (self.selectedItems.count == 0) {
        return;
    }
    OTStore *store = [OTStore sharedStore];
    OTPlaylist *playlist = [store playlistWithId:self.playlistId];
    if (!playlist) {
        [OTTheme showToast:@"La lista ya no existe" inView:self.view];
        return;
    }
    NSArray<OTItem *> *items = [self.selectedItems copy];
    NSInteger added = [store addItems:items toPlaylistWithId:self.playlistId];
    playlist = [store playlistWithId:self.playlistId];
    NSInteger started = 0;
    if (playlist.autoDownload) {
        for (OTItem *item in items) {
            if (!item.isPlayable || [store isDownloaded:item] ||
                [[OTDownloads sharedDownloads] isDownloadingItem:item]) {
                continue;
            }
            [[OTDownloads sharedDownloads] downloadItem:item progress:nil completion:nil];
            started++;
        }
    }
    [[NSNotificationCenter defaultCenter] postNotificationName:@"OTLibraryDidChangeNotification" object:nil];

    NSString *message = nil;
    if (started > 0 && added > 0) {
        message = started == 1
            ? @"1 canción añadida y descargándose"
            : [NSString stringWithFormat:@"%ld canciones añadidas y descargándose", (long)started];
    } else if (added > 0) {
        message = added == 1
            ? @"1 canción añadida a la lista"
            : [NSString stringWithFormat:@"%ld canciones añadidas a la lista", (long)added];
    } else if (started > 0) {
        message = @"Ya estaban en la lista: descargando…";
    } else {
        message = @"Ya estaban en la lista";
    }
    UIViewController *previous = nil;
    NSArray *controllers = self.navigationController.viewControllers;
    NSInteger index = [controllers indexOfObject:self];
    if (index > 0) {
        previous = controllers[index - 1];
    }
    [self.navigationController popViewControllerAnimated:YES];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        UIView *host = previous.isViewLoaded ? previous.view : nil;
        if (host) {
            [OTTheme showToast:message inView:host];
        }
    });
}

- (void)handleBack
{
    [self.searchTimer invalidate];
    [self.navigationController popViewControllerAnimated:YES];
}

@end
