//
//  OTDiskBrowserViewController.m
//  OpenTune 9
//

#import "OTDiskBrowserViewController.h"
#import "OTTheme.h"
#import "OTStore.h"
#import "OTComponents.h"
#import "OTLocalMedia.h"
#import "OTRootViewController.h"

#pragma mark - Entrada del disco

@interface OTDiskEntry : NSObject
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *path;
@property (nonatomic, assign) BOOL isDirectory;
@property (nonatomic, assign) BOOL isAudio;
@property (nonatomic, assign) BOOL hasAudioStats;
@property (nonatomic, assign) unsigned long long fileSize;
@property (nonatomic, assign) NSUInteger audioCount;
@property (nonatomic, assign) double duration; // -1 si aun no se conoce
@property (nonatomic, strong) NSDate *modificationDate;
@end

@implementation OTDiskEntry
@end

#pragma mark - Celda del explorador

@interface OTDiskCell : UITableViewCell
@property (nonatomic, strong) UIView *cardView;
@property (nonatomic, strong) UIView *iconCircle;
@property (nonatomic, strong) UIImageView *iconView;
@property (nonatomic, strong) UILabel *nameLabel;
@property (nonatomic, strong) UILabel *detailLabel;
@property (nonatomic, strong) UIImageView *chevronView;
@property (nonatomic, strong) UIImageView *checkView;
@property (nonatomic, copy) NSString *entryPath;
- (void)configureWithEntry:(OTDiskEntry *)entry selected:(BOOL)selected;
- (void)refreshDetailWithEntry:(OTDiskEntry *)entry;
@end

@implementation OTDiskCell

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

        _iconCircle = [[UIView alloc] initWithFrame:CGRectZero];
        _iconCircle.backgroundColor = [OTTheme surfaceHigh];
        _iconCircle.layer.cornerRadius = 13.0;
        [_cardView addSubview:_iconCircle];

        _iconView = [[UIImageView alloc] initWithFrame:CGRectZero];
        _iconView.contentMode = UIViewContentModeScaleAspectFit;
        [_iconCircle addSubview:_iconView];

        _nameLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _nameLabel.font = [OTTheme titleSmall];
        _nameLabel.textColor = [OTTheme text];
        _nameLabel.numberOfLines = 1;
        [_cardView addSubview:_nameLabel];

        _detailLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _detailLabel.font = [OTTheme bodySmall];
        _detailLabel.textColor = [OTTheme secondaryText];
        _detailLabel.numberOfLines = 1;
        [_cardView addSubview:_detailLabel];

        _chevronView = [[UIImageView alloc] initWithFrame:CGRectZero];
        _chevronView.image = [OTTheme icon:OTIconChevronRight size:20];
        _chevronView.tintColor = [OTTheme outline];
        _chevronView.contentMode = UIViewContentModeScaleAspectFit;
        [_cardView addSubview:_chevronView];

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
    CGFloat cardH = self.cardView.bounds.size.height;
    self.iconCircle.frame = CGRectMake(14.0, (cardH - 46.0) / 2.0, 46.0, 46.0);
    self.iconView.frame = CGRectMake(11.0, 11.0, 24.0, 24.0);
    self.checkView.frame = CGRectMake(self.cardView.bounds.size.width - 42.0, (cardH - 28.0) / 2.0, 28.0, 28.0);
    self.chevronView.frame = CGRectMake(self.cardView.bounds.size.width - 40.0, (cardH - 20.0) / 2.0, 20.0, 20.0);
    CGFloat textX = 74.0;
    CGFloat textWidth = self.cardView.bounds.size.width - textX - 58.0;
    self.nameLabel.frame = CGRectMake(textX, 12.0, textWidth, 22.0);
    self.detailLabel.frame = CGRectMake(textX, cardH - 32.0, textWidth, 18.0);
}

- (void)configureWithEntry:(OTDiskEntry *)entry selected:(BOOL)selected
{
    self.entryPath = entry.path;
    self.nameLabel.text = entry.name;
    self.iconView.image = [OTTheme icon:(entry.isDirectory ? OTIconFolder : OTIconMusicNote) size:24];
    self.iconView.tintColor = entry.isDirectory ? [OTTheme primary] : [OTTheme secondaryText];
    self.chevronView.hidden = !entry.isDirectory;
    self.checkView.hidden = entry.isDirectory;
    if (entry.isDirectory) {
        self.checkView.image = nil;
        self.checkView.backgroundColor = [UIColor clearColor];
    } else if (selected) {
        self.checkView.backgroundColor = [OTTheme primary];
        self.checkView.layer.borderColor = [OTTheme primary].CGColor;
        self.checkView.image = [OTTheme icon:OTIconCheck size:16 weight:2.4];
        self.checkView.tintColor = [OTTheme onPrimary];
    } else {
        self.checkView.backgroundColor = [UIColor clearColor];
        self.checkView.layer.borderColor = [OTTheme outline].CGColor;
        self.checkView.image = nil;
    }
    [self refreshDetailWithEntry:entry];
}

- (void)refreshDetailWithEntry:(OTDiskEntry *)entry
{
    if (entry.isDirectory) {
        if (entry.hasAudioStats) {
            NSString *files = [NSString stringWithFormat:@"%lu %@",
                               (unsigned long)entry.audioCount,
                               entry.audioCount == 1 ? @"archivo" : @"archivos"];
            self.detailLabel.text = [NSString stringWithFormat:@"%@ · %@",
                                     files, [OTTheme formatBytes:entry.fileSize]];
        } else {
            self.detailLabel.text = @"Carpeta";
        }
        return;
    }
    NSString *size = [OTTheme formatBytes:entry.fileSize];
    if (entry.duration > 0) {
        self.detailLabel.text = [NSString stringWithFormat:@"%@ · %@",
                                 [OTLocalMedia formattedClock:entry.duration], size];
    } else {
        self.detailLabel.text = [NSString stringWithFormat:@"… · %@", size];
    }
}

@end

#pragma mark - Explorador

@interface OTDiskBrowserViewController () <UITableViewDataSource, UITableViewDelegate, UITextFieldDelegate>

@property (nonatomic, strong) UIView *topBar;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UIButton *backButton;
@property (nonatomic, strong) UIButton *sortButton;

@property (nonatomic, strong) UIView *searchFieldBackground;
@property (nonatomic, strong) UITextField *searchField;
@property (nonatomic, strong) UIView *breadcrumbView;
@property (nonatomic, strong) UIImageView *breadcrumbIcon;
@property (nonatomic, strong) UILabel *breadcrumbLabel;
@property (nonatomic, strong) OTChipsView *quickChips;

@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UIActivityIndicatorView *spinner;
@property (nonatomic, strong) UILabel *emptyLabel;

@property (nonatomic, strong) UIView *actionBar;
@property (nonatomic, strong) UILabel *selectionLabel;
@property (nonatomic, strong) UIButton *clearButton;
@property (nonatomic, strong) UIButton *folderButton;
@property (nonatomic, strong) UIButton *selectedButton;

@property (nonatomic, strong) NSMutableArray<NSString *> *pathStack;
@property (nonatomic, copy) NSString *currentDirectory;
@property (nonatomic, strong) NSArray<OTDiskEntry *> *entries;
@property (nonatomic, strong) NSMutableSet<NSString *> *selectedPaths;
@property (nonatomic, copy) NSString *searchQuery;
@property (nonatomic, assign) BOOL searching;
@property (nonatomic, copy) NSString *searchBase;
@property (nonatomic, assign) NSInteger loadGeneration;
@property (nonatomic, assign) NSInteger searchGeneration;
@property (nonatomic, assign) NSUInteger currentFolderAudioCount;
@property (nonatomic, assign) unsigned long long currentFolderSize;
@property (nonatomic, assign) NSInteger sortMode;
@property (nonatomic, strong) NSTimer *searchTimer;
@property (nonatomic, assign) BOOL addingItems;

@end

@implementation OTDiskBrowserViewController

- (instancetype)init
{
    self = [super init];
    if (self) {
        _entries = @[];
        _selectedPaths = [NSMutableSet set];
        _pathStack = [NSMutableArray array];
        _sortMode = 0;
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
    [self buildSearchHeader];
    [self buildTable];
    [self buildActionBar];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(updateBottomInset)
                                                 name:OTBottomInsetDidChangeNotification
                                               object:nil];

    [self resolveInitialDirectory];
    [self updateActionBar];
}

- (void)viewWillAppear:(BOOL)animated
{
    [super viewWillAppear:animated];
    self.navigationController.interactivePopGestureRecognizer.enabled = (self.pathStack.count <= 1 && self.searchField.text.length == 0);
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

#pragma mark - Construccion de UI

- (void)buildTopBar
{
    self.topBar = [[UIView alloc] initWithFrame:CGRectZero];
    self.topBar.backgroundColor = [OTTheme background];
    [self.view addSubview:self.topBar];

    self.backButton = [OTTheme iconButton:OTIconBack size:22 color:[OTTheme text]
                                   target:self action:@selector(handleBack)];
    [self.topBar addSubview:self.backButton];

    self.titleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    self.titleLabel.font = [OTTheme headlineSmall];
    self.titleLabel.textColor = [OTTheme text];
    self.titleLabel.text = @"Examinar iPad";
    [self.topBar addSubview:self.titleLabel];

    self.sortButton = [OTTheme iconButton:OTIconSort size:22 color:[OTTheme secondaryText]
                                   target:self action:@selector(showSortOptions)];
    [self.topBar addSubview:self.sortButton];
}

- (void)buildSearchHeader
{
    self.searchFieldBackground = [[UIView alloc] initWithFrame:CGRectZero];
    self.searchFieldBackground.backgroundColor = [OTTheme surfaceContainer];
    self.searchFieldBackground.layer.cornerRadius = 22.0;
    self.searchFieldBackground.layer.borderWidth = 1.0;
    self.searchFieldBackground.layer.borderColor = [OTTheme cardBorder].CGColor;
    [self.view addSubview:self.searchFieldBackground];

    UIImageView *searchIcon = [[UIImageView alloc] initWithFrame:CGRectMake(16.0, 12.0, 20.0, 20.0)];
    searchIcon.image = [OTTheme icon:OTIconSearch size:20];
    searchIcon.tintColor = [OTTheme secondaryText];
    searchIcon.contentMode = UIViewContentModeScaleAspectFit;
    [self.searchFieldBackground addSubview:searchIcon];

    self.searchField = [[UITextField alloc] initWithFrame:CGRectZero];
    self.searchField.font = [OTTheme bodyLarge];
    self.searchField.textColor = [OTTheme text];
    self.searchField.tintColor = [OTTheme primary];
    self.searchField.attributedPlaceholder =
        [[NSAttributedString alloc] initWithString:@"Buscar carpeta o canción"
                                        attributes:@{NSForegroundColorAttributeName: [OTTheme outline]}];
    self.searchField.returnKeyType = UIReturnKeySearch;
    self.searchField.clearButtonMode = UITextFieldViewModeWhileEditing;
    self.searchField.autocorrectionType = UITextAutocorrectionTypeNo;
    self.searchField.autocapitalizationType = UITextAutocapitalizationTypeNone;
    self.searchField.delegate = self;
    [self.searchField addTarget:self action:@selector(searchTextChanged:)
               forControlEvents:UIControlEventEditingChanged];
    [self.searchFieldBackground addSubview:self.searchField];

    self.breadcrumbView = [[UIView alloc] initWithFrame:CGRectZero];
    [self.view addSubview:self.breadcrumbView];

    self.breadcrumbIcon = [[UIImageView alloc] initWithFrame:CGRectMake(18.0, 5.0, 16.0, 16.0)];
    self.breadcrumbIcon.image = [OTTheme icon:OTIconFolder size:16];
    self.breadcrumbIcon.tintColor = [OTTheme secondaryText];
    self.breadcrumbIcon.contentMode = UIViewContentModeScaleAspectFit;
    [self.breadcrumbView addSubview:self.breadcrumbIcon];

    self.breadcrumbLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    self.breadcrumbLabel.font = [OTTheme labelMedium];
    self.breadcrumbLabel.textColor = [OTTheme secondaryText];
    self.breadcrumbLabel.lineBreakMode = NSLineBreakByTruncatingMiddle;
    [self.breadcrumbView addSubview:self.breadcrumbLabel];

    self.quickChips = [[OTChipsView alloc] initWithFrame:CGRectZero];
    [self.quickChips setTitles:@[@"Media", @"Descargas", @"Documentos", @"Música", @"Audiolibros"]
                         icons:@[@(OTIconFolder), @(OTIconDownload), @(OTIconStorage),
                                 @(OTIconMusicNote), @(OTIconAlbum)]
                 selectedIndex:0];
    __weak typeof(self) weakSelf = self;
    self.quickChips.onSelect = ^(NSInteger index) {
        [weakSelf openQuickChip:index];
    };
    [self.view addSubview:self.quickChips];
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
    [self.tableView registerClass:[OTDiskCell class] forCellReuseIdentifier:@"OTDiskCell"];
    [self.view addSubview:self.tableView];

    self.spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleWhiteLarge];
    self.spinner.color = [OTTheme primary];
    self.spinner.hidesWhenStopped = YES;
    [self.view addSubview:self.spinner];

    self.emptyLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    self.emptyLabel.font = [OTTheme bodyMedium];
    self.emptyLabel.textColor = [OTTheme secondaryText];
    self.emptyLabel.textAlignment = NSTextAlignmentCenter;
    self.emptyLabel.numberOfLines = 3;
    self.emptyLabel.hidden = YES;
    [self.view addSubview:self.emptyLabel];
}

- (void)buildActionBar
{
    self.actionBar = [[UIView alloc] initWithFrame:CGRectZero];
    self.actionBar.backgroundColor = [OTTheme surfaceContainer];
    self.actionBar.layer.cornerRadius = 22.0;
    self.actionBar.layer.borderWidth = 1.0;
    self.actionBar.layer.borderColor = [OTTheme cardBorder].CGColor;
    [self.view addSubview:self.actionBar];

    self.selectionLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    self.selectionLabel.font = [OTTheme labelLarge];
    self.selectionLabel.textColor = [OTTheme text];
    [self.actionBar addSubview:self.selectionLabel];

    self.clearButton = [UIButton buttonWithType:UIButtonTypeCustom];
    self.clearButton.titleLabel.font = [OTTheme labelMedium];
    [self.clearButton setTitle:@"Limpiar selección" forState:UIControlStateNormal];
    [self.clearButton setTitleColor:[OTTheme secondaryText] forState:UIControlStateNormal];
    [self.clearButton addTarget:self action:@selector(clearSelection) forControlEvents:UIControlEventTouchUpInside];
    [self.actionBar addSubview:self.clearButton];

    self.folderButton = OTPillButton(@"Añadir carpeta completa", OTIconFolder, NO);
    self.folderButton.layer.cornerRadius = 24.0;
    self.folderButton.backgroundColor = [UIColor clearColor];
    self.folderButton.layer.borderWidth = 1.0;
    self.folderButton.layer.borderColor = [OTTheme outline].CGColor;
    [self.folderButton setTitleColor:[OTTheme text] forState:UIControlStateNormal];
    self.folderButton.tintColor = [OTTheme text];
    self.folderButton.titleLabel.adjustsFontSizeToFitWidth = YES;
    self.folderButton.titleLabel.minimumScaleFactor = 0.75;
    [self.folderButton addTarget:self action:@selector(addWholeFolder) forControlEvents:UIControlEventTouchUpInside];
    [self.actionBar addSubview:self.folderButton];

    self.selectedButton = OTPillButton(@"Añadir seleccionados", OTIconDone, YES);
    self.selectedButton.layer.cornerRadius = 24.0;
    self.selectedButton.titleLabel.adjustsFontSizeToFitWidth = YES;
    self.selectedButton.titleLabel.minimumScaleFactor = 0.75;
    [self.selectedButton addTarget:self action:@selector(addSelectedFiles) forControlEvents:UIControlEventTouchUpInside];
    [self.actionBar addSubview:self.selectedButton];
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
    self.titleLabel.frame = CGRectMake(56.0, top + 6.0, width - 164.0, 44.0);
    self.sortButton.frame = CGRectMake(width - 48.0, top + 6.0, 44.0, 44.0);

    CGFloat searchY = top + 56.0;
    self.searchFieldBackground.frame = CGRectMake(16.0, searchY + 6.0, width - 32.0, 44.0);
    self.searchField.frame = CGRectMake(48.0, 0, width - 32.0 - 48.0 - 42.0, 44.0);

    CGFloat breadcrumbY = searchY + 56.0;
    self.breadcrumbView.frame = CGRectMake(0, breadcrumbY, width, 28.0);
    self.breadcrumbLabel.frame = CGRectMake(42.0, 2.0, width - 58.0, 24.0);

    CGFloat chipsY = breadcrumbY + 28.0;
    self.quickChips.frame = CGRectMake(0, chipsY, width, 44.0);

    CGFloat tableY = chipsY + 48.0;
    self.tableView.frame = CGRectMake(0, tableY, width, height - tableY);
    self.spinner.center = CGPointMake(width / 2.0, height / 2.0 - 40.0);
    self.emptyLabel.frame = CGRectMake(32.0, tableY + 80.0, width - 64.0, 90.0);

    CGFloat barWidth = width - 32.0;
    CGFloat barHeight = 104.0;
    CGFloat barY = height - OTBottomInset() - barHeight;
    CGFloat buttonY = 44.0;
    if (self.picksFolderForNewPlaylist) {
        barHeight = 104.0;
        self.actionBar.frame = CGRectMake(16.0, height - OTBottomInset() - barHeight, barWidth, barHeight);
        self.selectionLabel.frame = CGRectMake(18.0, 8.0, barWidth - 36.0, 26.0);
        self.clearButton.hidden = YES;
        self.selectedButton.hidden = YES;
        self.folderButton.frame = CGRectMake(12.0, buttonY, barWidth - 24.0, 48.0);
    } else {
        self.actionBar.frame = CGRectMake(16.0, barY, barWidth, barHeight);
        self.selectionLabel.frame = CGRectMake(18.0, 8.0, barWidth - 140.0, 26.0);
        self.clearButton.frame = CGRectMake(barWidth - 124.0, 5.0, 112.0, 32.0);
        CGFloat buttonWidth = (barWidth - 36.0) / 2.0;
        self.folderButton.frame = CGRectMake(12.0, buttonY, buttonWidth, 48.0);
        self.selectedButton.frame = CGRectMake(24.0 + buttonWidth, buttonY, buttonWidth, 48.0);
    }

    [self updateBottomInset];
}

- (void)updateBottomInset
{
    if (!self.isViewLoaded) {
        return;
    }
    CGFloat inset = OTBottomInset() + 104.0 + 20.0;
    self.tableView.contentInset = UIEdgeInsetsMake(4.0, 0, inset, 0);
    self.tableView.scrollIndicatorInsets = self.tableView.contentInset;
    if (self.actionBar.superview) {
        CGFloat barHeight = 104.0;
        CGRect frame = self.actionBar.frame;
        frame.origin.y = self.view.bounds.size.height - OTBottomInset() - barHeight;
        self.actionBar.frame = frame;
    }
}

#pragma mark - Directorios

- (NSString *)mediaRoot
{
    NSString *media = @"/var/mobile/Media";
    BOOL isDir = NO;
    if ([[NSFileManager defaultManager] fileExistsAtPath:media isDirectory:&isDir] && isDir) {
        return media;
    }
    NSArray *paths = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
    return paths.count > 0 ? paths[0] : NSHomeDirectory();
}

- (NSString *)firstExistingDirectory:(NSArray<NSString *> *)candidates fallback:(NSString *)fallback
{
    NSFileManager *fm = [NSFileManager defaultManager];
    for (NSString *candidate in candidates) {
        BOOL isDir = NO;
        if ([fm fileExistsAtPath:candidate isDirectory:&isDir] && isDir) {
            return candidate;
        }
    }
    return fallback ?: [self mediaRoot];
}

- (void)resolveInitialDirectory
{
    NSString *root = self.initialDirectory.length > 0 ? self.initialDirectory : [self mediaRoot];
    BOOL isDir = NO;
    NSFileManager *fm = [NSFileManager defaultManager];
    if (![fm fileExistsAtPath:root isDirectory:&isDir] || !isDir) {
        root = [self mediaRoot];
    }
    self.pathStack = [NSMutableArray arrayWithObject:root];
    self.currentDirectory = root;
    NSArray *quickPaths = [self quickChipPaths];
    NSInteger selected = -1;
    for (NSInteger i = 0; i < (NSInteger)quickPaths.count; i++) {
        if ([quickPaths[i] isEqualToString:root]) {
            selected = i;
            break;
        }
    }
    [self.quickChips setTitles:@[@"Media", @"Descargas", @"Documentos", @"Música", @"Audiolibros"]
                          icons:@[@(OTIconFolder), @(OTIconDownload), @(OTIconStorage),
                                  @(OTIconMusicNote), @(OTIconAlbum)]
                  selectedIndex:selected];
    [self loadCurrentDirectory];
}

- (NSArray<NSString *> *)quickChipPaths
{
    NSArray *docPaths = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
    NSString *documents = docPaths.count > 0 ? docPaths[0] : NSHomeDirectory();
    NSString *downloads = [[OTStore sharedStore] downloadsDirectory];
    NSString *media = [self mediaRoot];
    NSString *music = [self firstExistingDirectory:@[@"/var/mobile/Media/Música",
                                                     @"/var/mobile/Media/Music",
                                                     @"/var/mobile/Media/iTunes_Control/Music"] fallback:media];
    NSString *books = [self firstExistingDirectory:@[@"/var/mobile/Media/Audiolibros",
                                                     @"/var/mobile/Media/Audiobooks",
                                                     @"/var/mobile/Media/Books"] fallback:media];
    return @[media, downloads, documents, music, books];
}

- (void)openQuickChip:(NSInteger)index
{
    NSArray *paths = [self quickChipPaths];
    if (index < 0 || index >= (NSInteger)paths.count) {
        return;
    }
    NSString *target = paths[index];
    BOOL isDir = NO;
    if (![[NSFileManager defaultManager] fileExistsAtPath:target isDirectory:&isDir] || !isDir) {
        [OTTheme showToast:@"Esa carpeta no existe en este iPad" inView:self.view];
        return;
    }
    [self clearSearchState];
    self.pathStack = [NSMutableArray arrayWithObject:target];
    self.currentDirectory = target;
    [self loadCurrentDirectory];
}

- (void)openDirectory:(NSString *)directory push:(BOOL)push
{
    if (directory.length == 0) {
        return;
    }
    BOOL isDir = NO;
    if (![[NSFileManager defaultManager] fileExistsAtPath:directory isDirectory:&isDir] || !isDir) {
        [OTTheme showToast:@"La carpeta ya no existe" inView:self.view];
        return;
    }
    if (push) {
        [self.pathStack addObject:directory];
    }
    self.currentDirectory = directory;
    [self loadCurrentDirectory];
}

- (void)loadCurrentDirectory
{
    NSString *directory = self.currentDirectory;
    self.loadGeneration++;
    NSInteger generation = self.loadGeneration;
    self.searching = NO;
    self.entries = @[];
    [self.tableView reloadData];
    [self.spinner startAnimating];
    self.emptyLabel.hidden = YES;
    self.breadcrumbLabel.text = directory;

    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NSFileManager *fm = [NSFileManager defaultManager];
        NSError *error = nil;
        NSArray *contents = [fm contentsOfDirectoryAtPath:directory error:&error];
        NSMutableArray<OTDiskEntry *> *entries = [NSMutableArray array];
        NSUInteger folderAudioCount = 0;
        unsigned long long folderSize = 0;
        if (contents) {
            for (NSString *name in contents) {
                if ([name hasPrefix:@"."]) {
                    continue;
                }
                NSString *full = [directory stringByAppendingPathComponent:name];
                BOOL isDir = NO;
                if (![fm fileExistsAtPath:full isDirectory:&isDir]) {
                    continue;
                }
                if (isDir) {
                    OTDiskEntry *entry = [[OTDiskEntry alloc] init];
                    entry.name = name;
                    entry.path = full;
                    entry.isDirectory = YES;
                    entry.duration = -1;
                    unsigned long long size = 0;
                    NSUInteger count = [OTLocalMedia countAudioFilesInDirectory:full maxSize:&size];
                    entry.audioCount = count;
                    entry.fileSize = size;
                    entry.hasAudioStats = YES;
                    entry.modificationDate = [fm attributesOfItemAtPath:full error:NULL][NSFileModificationDate];
                    [entries addObject:entry];
                } else if ([OTLocalMedia isAudioFileAtPath:full]) {
                    OTDiskEntry *entry = [[OTDiskEntry alloc] init];
                    entry.name = name;
                    entry.path = full;
                    entry.isDirectory = NO;
                    entry.isAudio = YES;
                    entry.duration = -1;
                    NSDictionary *attrs = [fm attributesOfItemAtPath:full error:NULL];
                    entry.fileSize = attrs.fileSize;
                    entry.modificationDate = attrs[NSFileModificationDate];
                    [entries addObject:entry];
                }
            }
        }
        NSUInteger totalFolderAudio = [OTLocalMedia countAudioFilesInDirectory:directory maxSize:&folderSize];
        folderAudioCount = totalFolderAudio;
        NSArray<OTDiskEntry *> *sorted = [weakSelf sortedEntries:entries];
        dispatch_async(dispatch_get_main_queue(), ^{
            __strong typeof(weakSelf) strongSelf = weakSelf;
            if (!strongSelf || strongSelf.loadGeneration != generation) {
                return;
            }
            strongSelf.entries = sorted;
            strongSelf.currentFolderAudioCount = folderAudioCount;
            strongSelf.currentFolderSize = folderSize;
            strongSelf.searching = NO;
            [strongSelf.spinner stopAnimating];
            [strongSelf.tableView reloadData];
            if (sorted.count == 0) {
                strongSelf.emptyLabel.text = error ? @"No se puede acceder a esta carpeta.\nComprueba los permisos del iPad." : @"No hay carpetas ni archivos de música aquí.";
                strongSelf.emptyLabel.hidden = NO;
            }
            [strongSelf updateActionBar];
            strongSelf.navigationController.interactivePopGestureRecognizer.enabled = (strongSelf.pathStack.count <= 1 && strongSelf.searchField.text.length == 0);
        });
    });
}

- (NSArray<OTDiskEntry *> *)sortedEntries:(NSArray<OTDiskEntry *> *)source
{
    NSInteger mode = self.sortMode;
    NSArray<OTDiskEntry *> *sorted = [source sortedArrayUsingComparator:^NSComparisonResult(OTDiskEntry *a, OTDiskEntry *b) {
        if (a.isDirectory != b.isDirectory) {
            return a.isDirectory ? NSOrderedAscending : NSOrderedDescending;
        }
        if (mode == 1) {
            if (a.fileSize != b.fileSize) {
                return a.fileSize > b.fileSize ? NSOrderedAscending : NSOrderedDescending;
            }
        } else if (mode == 2) {
            NSDate *da = a.modificationDate ?: [NSDate distantPast];
            NSDate *db = b.modificationDate ?: [NSDate distantPast];
            NSComparisonResult result = [db compare:da];
            if (result != NSOrderedSame) {
                return result;
            }
        }
        return [a.name localizedCaseInsensitiveCompare:b.name];
    }];
    return sorted;
}

#pragma mark - Busqueda

- (BOOL)textFieldShouldReturn:(UITextField *)textField
{
    [self.searchTimer invalidate];
    [textField resignFirstResponder];
    [self performSearchWithQuery:textField.text];
    return YES;
}

- (void)searchTextChanged:(UITextField *)textField
{
    [self.searchTimer invalidate];
    NSString *text = [textField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (text.length == 0) {
        [self clearSearchState];
        [self loadCurrentDirectory];
        return;
    }
    self.searchTimer = [NSTimer scheduledTimerWithTimeInterval:0.35
                                                        target:self
                                                      selector:@selector(searchTimerFired:)
                                                      userInfo:nil
                                                       repeats:NO];
}

- (void)searchTimerFired:(NSTimer *)timer
{
    [self performSearchWithQuery:self.searchField.text];
}

- (void)clearSearchState
{
    [self.searchTimer invalidate];
    self.searchTimer = nil;
    self.searchQuery = nil;
    self.searching = NO;
    self.searchGeneration++;
    if (self.searchField.text.length > 0) {
        self.searchField.text = @"";
    }
}

- (void)performSearchWithQuery:(NSString *)rawQuery
{
    NSString *query = [rawQuery stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (query.length == 0) {
        [self clearSearchState];
        [self loadCurrentDirectory];
        return;
    }
    self.searchQuery = query;
    self.searching = YES;
    [self updateActionBar];
    self.searchGeneration++;
    NSInteger generation = self.searchGeneration;
    NSString *base = self.pathStack.firstObject ?: self.currentDirectory;
    self.searchBase = base;
    [self.spinner startAnimating];
    self.emptyLabel.hidden = YES;
    self.breadcrumbLabel.text = [NSString stringWithFormat:@"Buscando en %@", base];

    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NSFileManager *fm = [NSFileManager defaultManager];
        NSDirectoryEnumerator *enumerator = [fm enumeratorAtPath:base];
        NSMutableArray<OTDiskEntry *> *results = [NSMutableArray array];
        NSUInteger visited = 0;
        for (NSString *relative in enumerator) {
            if (++visited > 8000 || results.count >= 300) {
                break;
            }
            NSArray *components = [relative componentsSeparatedByString:@"/"];
            if (components.count > 10) {
                [enumerator skipDescendants];
                continue;
            }
            BOOL hidden = NO;
            for (NSString *component in components) {
                if ([component hasPrefix:@"."]) {
                    hidden = YES;
                    break;
                }
            }
            if (hidden) {
                [enumerator skipDescendants];
                continue;
            }
            NSString *full = [base stringByAppendingPathComponent:relative];
            BOOL isDir = NO;
            if (![fm fileExistsAtPath:full isDirectory:&isDir]) {
                continue;
            }
            NSString *name = [relative lastPathComponent];
            if ([name rangeOfString:query options:NSCaseInsensitiveSearch].location == NSNotFound) {
                continue;
            }
            if (isDir) {
                OTDiskEntry *entry = [[OTDiskEntry alloc] init];
                entry.name = name;
                entry.path = full;
                entry.isDirectory = YES;
                entry.duration = -1;
                entry.hasAudioStats = NO;
                [results addObject:entry];
            } else if ([OTLocalMedia isAudioFileAtPath:full]) {
                OTDiskEntry *entry = [[OTDiskEntry alloc] init];
                entry.name = name;
                entry.path = full;
                entry.isDirectory = NO;
                entry.isAudio = YES;
                entry.duration = -1;
                NSDictionary *attrs = [fm attributesOfItemAtPath:full error:NULL];
                entry.fileSize = attrs.fileSize;
                entry.modificationDate = attrs[NSFileModificationDate];
                [results addObject:entry];
            }
        }
        NSArray<OTDiskEntry *> *sorted = [weakSelf sortedEntries:results];
        dispatch_async(dispatch_get_main_queue(), ^{
            __strong typeof(weakSelf) strongSelf = weakSelf;
            if (!strongSelf || strongSelf.searchGeneration != generation) {
                return;
            }
            strongSelf.entries = sorted;
            strongSelf.searching = YES;
            [strongSelf.spinner stopAnimating];
            [strongSelf.tableView reloadData];
            if (sorted.count == 0) {
                strongSelf.emptyLabel.text = [NSString stringWithFormat:@"No se encontró «%@» en esta zona del iPad.", query];
                strongSelf.emptyLabel.hidden = NO;
            }
        });
    });
}

#pragma mark - Tabla

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    return self.entries.count;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath
{
    return 80.0;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    OTDiskCell *cell = [tableView dequeueReusableCellWithIdentifier:@"OTDiskCell" forIndexPath:indexPath];
    OTDiskEntry *entry = self.entries[indexPath.row];
    [cell configureWithEntry:entry selected:[self.selectedPaths containsObject:entry.path]];
    if (!entry.isDirectory && entry.duration < 0) {
        __weak typeof(self) weakSelf = self;
        __weak OTDiskCell *weakCell = cell;
        NSString *path = entry.path;
        [OTLocalMedia durationForPath:path completion:^(double duration) {
            __strong typeof(weakSelf) strongSelf = weakSelf;
            if (!strongSelf) {
                return;
            }
            entry.duration = duration;
            if ([weakCell.entryPath isEqualToString:path]) {
                [weakCell refreshDetailWithEntry:entry];
            }
        }];
    }
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.row >= (NSInteger)self.entries.count) {
        return;
    }
    OTDiskEntry *entry = self.entries[indexPath.row];
    if (entry.isDirectory) {
        if (self.searching) {
            [self clearSearchState];
        }
        [self openDirectory:entry.path push:YES];
        return;
    }
    if (self.addingItems || self.picksFolderForNewPlaylist) {
        return;
    }
    if ([self.selectedPaths containsObject:entry.path]) {
        [self.selectedPaths removeObject:entry.path];
    } else {
        [self.selectedPaths addObject:entry.path];
    }
    [self.tableView reloadRowsAtIndexPaths:@[indexPath] withRowAnimation:UITableViewRowAnimationNone];
    [self updateActionBar];
}

#pragma mark - Acciones de seleccion

- (void)clearSelection
{
    if (self.picksFolderForNewPlaylist) {
        return;
    }
    [self.selectedPaths removeAllObjects];
    [self.tableView reloadData];
    [self updateActionBar];
}

- (void)updateActionBar
{
    if (self.picksFolderForNewPlaylist) {
        NSUInteger folderCount = self.searching ? 0 : self.currentFolderAudioCount;
        self.selectionLabel.text = folderCount > 0
            ? [NSString stringWithFormat:@"%lu %@ en esta carpeta · %@",
               (unsigned long)folderCount,
               folderCount == 1 ? @"canción" : @"canciones",
               [OTTheme formatBytes:self.currentFolderSize]]
            : @"Elige una carpeta con música";
        NSString *folderTitle = folderCount > 0
            ? [NSString stringWithFormat:@"Crear lista con esta carpeta (%lu)", (unsigned long)folderCount]
            : @"Crear lista con esta carpeta";
        [self.folderButton setTitle:folderTitle forState:UIControlStateNormal];
        self.folderButton.enabled = (folderCount > 0) && !self.addingItems;
        self.folderButton.alpha = self.folderButton.enabled ? 1.0 : 0.5;
        self.clearButton.hidden = YES;
        self.selectedButton.hidden = YES;
        return;
    }
    self.selectedButton.hidden = NO;
    NSUInteger count = self.selectedPaths.count;
    self.selectionLabel.text = count == 1
        ? @"1 archivo seleccionado"
        : [NSString stringWithFormat:@"%lu archivos seleccionados", (unsigned long)count];
    self.clearButton.hidden = (count == 0);
    [self.selectedButton setTitle:(count > 0
        ? [NSString stringWithFormat:@"Añadir seleccionados (%lu)", (unsigned long)count]
        : @"Añadir seleccionados")
                         forState:UIControlStateNormal];
    self.selectedButton.enabled = (count > 0) && !self.addingItems;
    self.selectedButton.alpha = self.selectedButton.enabled ? 1.0 : 0.5;

    NSUInteger folderCount = self.searching ? 0 : self.currentFolderAudioCount;
    NSString *folderTitle = folderCount > 0
        ? [NSString stringWithFormat:@"Añadir carpeta completa (%lu)", (unsigned long)folderCount]
        : @"Añadir carpeta completa";
    [self.folderButton setTitle:folderTitle forState:UIControlStateNormal];
    self.folderButton.enabled = (folderCount > 0) && !self.addingItems;
    self.folderButton.alpha = self.folderButton.enabled ? 1.0 : 0.5;
}

- (void)addWholeFolder
{
    if (self.addingItems) {
        return;
    }
    NSString *directory = self.currentDirectory;
    if (directory.length == 0) {
        return;
    }
    if (self.picksFolderForNewPlaylist) {
        if (self.currentFolderAudioCount == 0) {
            [OTTheme showToast:@"Esta carpeta no tiene archivos de audio" inView:self.view];
            return;
        }
        if (self.onFolderChosen) {
            self.onFolderChosen(directory);
        }
        return;
    }
    [self beginAdding];
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NSArray<NSString *> *files = [OTLocalMedia audioFilesInDirectory:directory recursive:YES limit:2000];
        if (files.count == 0) {
            dispatch_async(dispatch_get_main_queue(), ^{
                [weakSelf finishAddingPaths:@[]];
            });
            return;
        }
        [OTLocalMedia loadItemsForPaths:files completion:^(NSArray<OTItem *> *items) {
            [weakSelf finishAddingItems:items];
        }];
    });
}

- (void)addSelectedFiles
{
    if (self.addingItems) {
        return;
    }
    NSArray<NSString *> *paths = [[self.selectedPaths allObjects] filteredArrayUsingPredicate:
                                   [NSPredicate predicateWithBlock:^BOOL(NSString *path, NSDictionary *bindings) {
        return [OTLocalMedia isAudioFileAtPath:path] &&
               [[NSFileManager defaultManager] fileExistsAtPath:path];
    }]];
    if (paths.count == 0) {
        [OTTheme showToast:@"Selecciona al menos un archivo de audio" inView:self.view];
        return;
    }
    [self beginAdding];
    __weak typeof(self) weakSelf = self;
    [OTLocalMedia loadItemsForPaths:paths completion:^(NSArray<OTItem *> *items) {
        [weakSelf finishAddingItems:items];
    }];
}

- (void)beginAdding
{
    self.addingItems = YES;
    [self updateActionBar];
    self.selectedButton.enabled = NO;
    self.folderButton.enabled = NO;
}

- (void)finishAddingPaths:(NSArray<NSString *> *)paths
{
    (void)paths;
    self.addingItems = NO;
    [self updateActionBar];
    [OTTheme showToast:@"No se encontraron archivos de audio" inView:self.view];
}

- (void)finishAddingItems:(NSArray<OTItem *> *)items
{
    if (items.count == 0) {
        [self finishAddingPaths:nil];
        return;
    }
    OTStore *store = [OTStore sharedStore];
    if (![store playlistWithId:self.playlistId]) {
        self.addingItems = NO;
        [self updateActionBar];
        [OTTheme showToast:@"La lista ya no existe" inView:self.view];
        return;
    }
    NSInteger added = [store addItems:items toPlaylistWithId:self.playlistId];
    self.addingItems = NO;
    [self updateActionBar];
    [[NSNotificationCenter defaultCenter] postNotificationName:@"OTLibraryDidChangeNotification" object:nil];
    if (added == 0) {
        [OTTheme showToast:@"Esos archivos ya estaban en la lista" inView:self.view];
        return;
    }
    [self.selectedPaths removeAllObjects];
    if (self.onItemsAdded) {
        self.onItemsAdded(added);
    } else if (self.navigationController.topViewController == self) {
        [self.navigationController popViewControllerAnimated:YES];
    }
}

#pragma mark - Navegacion y orden

- (void)handleBack
{
    if (self.searchField.text.length > 0 || self.searching) {
        [self.searchField resignFirstResponder];
        [self clearSearchState];
        [self loadCurrentDirectory];
        return;
    }
    if (self.pathStack.count > 1) {
        [self.pathStack removeLastObject];
        self.currentDirectory = self.pathStack.lastObject;
        [self loadCurrentDirectory];
        return;
    }
    [self.navigationController popViewControllerAnimated:YES];
}

- (void)showSortOptions
{
    NSArray *names = @[@"Nombre", @"Tamaño", @"Fecha"];
    __weak typeof(self) weakSelf = self;
    NSMutableArray<OTSheetAction *> *actions = [NSMutableArray array];
    for (NSInteger i = 0; i < (NSInteger)names.count; i++) {
        OTSheetAction *action = [OTSheetAction actionWithTitle:names[i]
                                                          icon:OTIconSort
                                                       handler:^{
            weakSelf.sortMode = i;
            weakSelf.entries = [weakSelf sortedEntries:weakSelf.entries];
            [weakSelf.tableView reloadData];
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

@end
