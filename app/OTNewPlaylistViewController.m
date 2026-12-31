//
//  OTNewPlaylistViewController.m
//  OpenTune 9
//

#import "OTNewPlaylistViewController.h"
#import "OTTheme.h"
#import "OTStore.h"
#import "OTComponents.h"
#import "OTRootViewController.h"
#import "OTPlaylistDetailViewController.h"
#import "OTDiskBrowserViewController.h"
#import "OTAddMusicViewController.h"

typedef NS_ENUM(NSInteger, OTNewPlaylistSource) {
    OTNewPlaylistSourceNone = 0,
    OTNewPlaylistSourceDisk,
    OTNewPlaylistSourceOpenTune
};

@interface OTNewPlaylistSourceCard : UIControl

@property (nonatomic, assign) OTNewPlaylistSource source;
@property (nonatomic, strong) UIView *cardView;
@property (nonatomic, strong) UIView *iconCircle;
@property (nonatomic, strong) UIImageView *iconView;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *subtitleLabel;
@property (nonatomic, strong) UIImageView *checkView;
@property (nonatomic, assign, getter=isChosen) BOOL chosen;

- (instancetype)initWithTitle:(NSString *)title
                     subtitle:(NSString *)subtitle
                         icon:(OTIcon)icon
                       source:(OTNewPlaylistSource)source;

@end

@implementation OTNewPlaylistSourceCard

- (instancetype)initWithTitle:(NSString *)title
                     subtitle:(NSString *)subtitle
                         icon:(OTIcon)icon
                       source:(OTNewPlaylistSource)source
{
    self = [super initWithFrame:CGRectZero];
    if (self) {
        _source = source;
        self.backgroundColor = [UIColor clearColor];

        _cardView = [[UIView alloc] initWithFrame:CGRectZero];
        _cardView.backgroundColor = [OTTheme surface];
        _cardView.layer.cornerRadius = 22.0;
        _cardView.layer.borderWidth = 1.0;
        _cardView.layer.borderColor = [OTTheme cardBorder].CGColor;
        _cardView.userInteractionEnabled = NO;
        [self addSubview:_cardView];

        _iconCircle = [[UIView alloc] initWithFrame:CGRectZero];
        _iconCircle.backgroundColor = [OTTheme primaryContainer];
        _iconCircle.layer.cornerRadius = 25.0;
        _iconCircle.userInteractionEnabled = NO;
        [_cardView addSubview:_iconCircle];

        _iconView = [[UIImageView alloc] initWithFrame:CGRectZero];
        _iconView.image = [OTTheme icon:icon size:24];
        _iconView.tintColor = [OTTheme primary];
        _iconView.contentMode = UIViewContentModeScaleAspectFit;
        [_iconCircle addSubview:_iconView];

        _titleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _titleLabel.font = [OTTheme titleMedium];
        _titleLabel.textColor = [OTTheme text];
        _titleLabel.text = title;
        _titleLabel.numberOfLines = 1;
        [_cardView addSubview:_titleLabel];

        _subtitleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _subtitleLabel.font = [OTTheme bodySmall];
        _subtitleLabel.textColor = [OTTheme secondaryText];
        _subtitleLabel.text = subtitle;
        _subtitleLabel.numberOfLines = 2;
        [_cardView addSubview:_subtitleLabel];

        _checkView = [[UIImageView alloc] initWithFrame:CGRectZero];
        _checkView.contentMode = UIViewContentModeScaleAspectFit;
        _checkView.layer.cornerRadius = 13.0;
        _checkView.layer.borderWidth = 2.0;
        _checkView.clipsToBounds = YES;
        [_cardView addSubview:_checkView];
    }
    return self;
}

- (void)setChosen:(BOOL)chosen
{
    _chosen = chosen;
    if (chosen) {
        self.cardView.layer.borderColor = [OTTheme primary].CGColor;
        self.cardView.backgroundColor = [OTTheme surfaceHigh];
        self.checkView.backgroundColor = [OTTheme primary];
        self.checkView.layer.borderColor = [OTTheme primary].CGColor;
        self.checkView.image = [OTTheme icon:OTIconCheck size:16 weight:2.4];
        self.checkView.tintColor = [OTTheme onPrimary];
    } else {
        self.cardView.layer.borderColor = [OTTheme cardBorder].CGColor;
        self.cardView.backgroundColor = [OTTheme surface];
        self.checkView.backgroundColor = [UIColor clearColor];
        self.checkView.layer.borderColor = [OTTheme outline].CGColor;
        self.checkView.image = nil;
    }
}

- (void)layoutSubviews
{
    [super layoutSubviews];
    self.cardView.frame = self.bounds;
    CGFloat width = self.bounds.size.width;
    CGFloat height = self.bounds.size.height;
    self.iconCircle.frame = CGRectMake(16.0, (height - 50.0) / 2.0, 50.0, 50.0);
    self.iconView.frame = CGRectMake(13.0, 13.0, 24.0, 24.0);
    self.checkView.frame = CGRectMake(width - 42.0, (height - 26.0) / 2.0, 26.0, 26.0);
    CGFloat textX = 80.0;
    CGFloat textWidth = width - textX - 56.0;
    self.titleLabel.frame = CGRectMake(textX, height / 2.0 - 25.0, textWidth, 24.0);
    self.subtitleLabel.frame = CGRectMake(textX, height / 2.0 + 1.0, textWidth, 32.0);
}

@end

@interface OTNewPlaylistViewController () <UITextFieldDelegate>

@property (nonatomic, strong) UIScrollView *scrollView;
@property (nonatomic, strong) UIView *topBar;
@property (nonatomic, strong) UIButton *backButton;
@property (nonatomic, strong) UILabel *topTitleLabel;

@property (nonatomic, strong) UILabel *heroTitle;
@property (nonatomic, strong) UILabel *heroSubtitle;

@property (nonatomic, strong) UIView *nameCard;
@property (nonatomic, strong) UILabel *nameLabel;
@property (nonatomic, strong) UITextField *nameField;

@property (nonatomic, strong) UIView *autoCard;
@property (nonatomic, strong) UIView *autoIconCircle;
@property (nonatomic, strong) UIImageView *autoIcon;
@property (nonatomic, strong) UILabel *autoTitle;
@property (nonatomic, strong) UILabel *autoSubtitle;
@property (nonatomic, strong) OTSwitch *autoSwitch;

@property (nonatomic, strong) UILabel *sourceSectionLabel;
@property (nonatomic, strong) OTNewPlaylistSourceCard *diskCard;
@property (nonatomic, strong) OTNewPlaylistSourceCard *openTuneCard;

@property (nonatomic, strong) UIButton *createButton;
@property (nonatomic, assign) OTNewPlaylistSource selectedSource;

@end

@implementation OTNewPlaylistViewController

- (instancetype)init
{
    self = [super init];
    if (self) {
        _selectedSource = OTNewPlaylistSourceNone;
    }
    return self;
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.view.backgroundColor = [OTTheme background];
    self.automaticallyAdjustsScrollViewInsets = NO;
    self.edgesForExtendedLayout = UIRectEdgeNone;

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
    self.topTitleLabel.text = @"Nueva lista";
    [self.topBar addSubview:self.topTitleLabel];

    self.scrollView = [[UIScrollView alloc] initWithFrame:CGRectZero];
    self.scrollView.backgroundColor = [OTTheme background];
    self.scrollView.alwaysBounceVertical = YES;
    self.scrollView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    [self.view addSubview:self.scrollView];

    self.heroTitle = [[UILabel alloc] initWithFrame:CGRectZero];
    self.heroTitle.font = [OTTheme headlineMedium];
    self.heroTitle.textColor = [OTTheme text];
    self.heroTitle.text = @"Crea tu lista";
    self.heroTitle.numberOfLines = 1;
    [self.scrollView addSubview:self.heroTitle];

    self.heroSubtitle = [[UILabel alloc] initWithFrame:CGRectZero];
    self.heroSubtitle.font = [OTTheme bodyMedium];
    self.heroSubtitle.textColor = [OTTheme secondaryText];
    self.heroSubtitle.text = @"Ponle un nombre y elige qué añadir. Podrás añadir más música cuando quieras.";
    self.heroSubtitle.numberOfLines = 2;
    [self.scrollView addSubview:self.heroSubtitle];

    [self buildNameCard];
    [self buildAutoDownloadCard];
    [self buildSourceCards];

    self.createButton = OTPillButton(@"Crear lista", OTIconDone, YES);
    self.createButton.layer.cornerRadius = 26.0;
    self.createButton.titleLabel.font = [OTTheme titleMedium];
    [self.createButton addTarget:self action:@selector(createPlaylist) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.createButton];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(keyboardWillChange:)
                                                 name:UIKeyboardWillChangeFrameNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(keyboardWillHide:)
                                                 name:UIKeyboardWillHideNotification
                                               object:nil];

    [self updateSelectionAppearance];
}

- (void)dealloc
{
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (UIStatusBarStyle)preferredStatusBarStyle
{
    return UIStatusBarStyleLightContent;
}

#pragma mark - Construccion

- (void)buildNameCard
{
    self.nameCard = [[UIView alloc] initWithFrame:CGRectZero];
    self.nameCard.backgroundColor = [OTTheme surface];
    self.nameCard.layer.cornerRadius = 22.0;
    self.nameCard.layer.borderWidth = 1.0;
    self.nameCard.layer.borderColor = [OTTheme cardBorder].CGColor;
    [self.scrollView addSubview:self.nameCard];

    UIImageView *icon = [[UIImageView alloc] initWithFrame:CGRectMake(18.0, 18.0, 22.0, 22.0)];
    icon.image = [OTTheme icon:OTIconPlaylist size:22];
    icon.tintColor = [OTTheme primary];
    icon.contentMode = UIViewContentModeScaleAspectFit;
    [self.nameCard addSubview:icon];

    self.nameLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    self.nameLabel.font = [OTTheme labelMedium];
    self.nameLabel.textColor = [OTTheme secondaryText];
    self.nameLabel.text = @"NOMBRE DE LA LISTA";
    [self.nameCard addSubview:self.nameLabel];

    self.nameField = [[UITextField alloc] initWithFrame:CGRectZero];
    self.nameField.font = [OTTheme titleLarge];
    self.nameField.textColor = [OTTheme text];
    self.nameField.tintColor = [OTTheme primary];
    self.nameField.attributedPlaceholder =
        [[NSAttributedString alloc] initWithString:@"Mi lista"
                                        attributes:@{NSForegroundColorAttributeName: [OTTheme outline]}];
    self.nameField.returnKeyType = UIReturnKeyDone;
    self.nameField.autocorrectionType = UITextAutocorrectionTypeNo;
    self.nameField.clearButtonMode = UITextFieldViewModeWhileEditing;
    self.nameField.delegate = self;
    [self.nameCard addSubview:self.nameField];
}

- (void)buildAutoDownloadCard
{
    self.autoCard = [[UIView alloc] initWithFrame:CGRectZero];
    self.autoCard.backgroundColor = [OTTheme surface];
    self.autoCard.layer.cornerRadius = 22.0;
    self.autoCard.layer.borderWidth = 1.0;
    self.autoCard.layer.borderColor = [OTTheme cardBorder].CGColor;
    [self.scrollView addSubview:self.autoCard];

    self.autoIconCircle = [[UIView alloc] initWithFrame:CGRectZero];
    self.autoIconCircle.backgroundColor = [OTTheme surfaceHigh];
    self.autoIconCircle.layer.cornerRadius = 21.0;
    [self.autoCard addSubview:self.autoIconCircle];

    self.autoIcon = [[UIImageView alloc] initWithFrame:CGRectZero];
    self.autoIcon.image = [OTTheme icon:OTIconDownload size:20];
    self.autoIcon.tintColor = [OTTheme primary];
    self.autoIcon.contentMode = UIViewContentModeScaleAspectFit;
    [self.autoIconCircle addSubview:self.autoIcon];

    self.autoTitle = [[UILabel alloc] initWithFrame:CGRectZero];
    self.autoTitle.font = [OTTheme titleSmall];
    self.autoTitle.textColor = [OTTheme text];
    self.autoTitle.text = @"Descargar automáticamente";
    [self.autoCard addSubview:self.autoTitle];

    self.autoSubtitle = [[UILabel alloc] initWithFrame:CGRectZero];
    self.autoSubtitle.font = [OTTheme bodySmall];
    self.autoSubtitle.textColor = [OTTheme secondaryText];
    self.autoSubtitle.text = @"Las canciones de OpenTune se guardan para escucharlas sin conexión.";
    self.autoSubtitle.numberOfLines = 2;
    [self.autoCard addSubview:self.autoSubtitle];

    self.autoSwitch = [[OTSwitch alloc] initWithFrame:CGRectZero];
    [self.autoSwitch setOn:YES animated:NO];
    [self.autoCard addSubview:self.autoSwitch];
}

- (void)buildSourceCards
{
    self.sourceSectionLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    self.sourceSectionLabel.font = [OTTheme labelLarge];
    self.sourceSectionLabel.textColor = [OTTheme secondaryText];
    self.sourceSectionLabel.text = @"AÑADIR MÚSICA (OPCIONAL)";
    [self.scrollView addSubview:self.sourceSectionLabel];

    __weak typeof(self) weakSelf = self;
    self.diskCard = [[OTNewPlaylistSourceCard alloc] initWithTitle:@"Desde el iPad"
                                                          subtitle:@"Una carpeta completa o archivos individuales"
                                                              icon:OTIconFolder
                                                            source:OTNewPlaylistSourceDisk];
    [self.diskCard addTarget:self action:@selector(selectDisk) forControlEvents:UIControlEventTouchUpInside];
    [self.scrollView addSubview:self.diskCard];

    self.openTuneCard = [[OTNewPlaylistSourceCard alloc] initWithTitle:@"Música de OpenTune"
                                                              subtitle:@"Busca canciones y añádelas a la lista"
                                                                  icon:OTIconMusicNote
                                                                source:OTNewPlaylistSourceOpenTune];
    [self.openTuneCard addTarget:self action:@selector(selectOpenTune) forControlEvents:UIControlEventTouchUpInside];
    [self.scrollView addSubview:self.openTuneCard];
    (void)weakSelf;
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

    CGFloat bottomBarHeight = 76.0;
    self.createButton.frame = CGRectMake(20.0, height - OTBottomInset() - bottomBarHeight + 12.0, width - 40.0, 52.0);
    self.scrollView.frame = CGRectMake(0, top + 56.0, width, height - top - 56.0 - OTBottomInset() - 24.0);
    [self layoutScrollContent];
    self.scrollView.contentInset = UIEdgeInsetsMake(0, 0, bottomBarHeight + 16.0, 0);
}

- (void)layoutScrollContent
{
    CGFloat width = self.scrollView.bounds.size.width;
    if (width <= 0) {
        return;
    }
    CGFloat side = 20.0;
    CGFloat contentWidth = width - side * 2.0;
    CGFloat y = 14.0;

    self.heroTitle.frame = CGRectMake(side, y, contentWidth, 36.0);
    y += 40.0;
    CGFloat subtitleHeight = 44.0;
    self.heroSubtitle.frame = CGRectMake(side, y, contentWidth, subtitleHeight);
    y += subtitleHeight + 14.0;

    self.nameCard.frame = CGRectMake(side, y, contentWidth, 104.0);
    [self.nameCard viewWithTag:100];
    CGFloat nameCardWidth = contentWidth;
    UIImageView *nameIcon = nil;
    for (UIView *sub in self.nameCard.subviews) {
        if ([sub isKindOfClass:[UIImageView class]]) {
            nameIcon = (UIImageView *)sub;
            break;
        }
    }
    nameIcon.frame = CGRectMake(20.0, 20.0, 22.0, 22.0);
    self.nameLabel.frame = CGRectMake(50.0, 19.0, nameCardWidth - 70.0, 20.0);
    self.nameField.frame = CGRectMake(20.0, 44.0, nameCardWidth - 40.0, 44.0);
    y += 104.0 + 12.0;

    self.autoCard.frame = CGRectMake(side, y, contentWidth, 92.0);
    self.autoIconCircle.frame = CGRectMake(16.0, 24.0, 42.0, 42.0);
    self.autoIcon.frame = CGRectMake(11.0, 11.0, 20.0, 20.0);
    self.autoSwitch.frame = CGRectMake(contentWidth - 16.0 - 48.0, 32.0, 48.0, 28.0);
    CGFloat autoTextX = 70.0;
    CGFloat autoTextWidth = contentWidth - autoTextX - 74.0;
    self.autoTitle.frame = CGRectMake(autoTextX, 19.0, autoTextWidth, 22.0);
    self.autoSubtitle.frame = CGRectMake(autoTextX, 43.0, autoTextWidth, 34.0);
    y += 92.0 + 22.0;

    self.sourceSectionLabel.frame = CGRectMake(side + 4.0, y, contentWidth - 8.0, 20.0);
    y += 28.0;

    self.diskCard.frame = CGRectMake(side, y, contentWidth, 86.0);
    y += 86.0 + 10.0;
    self.openTuneCard.frame = CGRectMake(side, y, contentWidth, 86.0);
    y += 86.0 + 12.0;

    self.scrollView.contentSize = CGSizeMake(width, y);
}

- (void)keyboardWillChange:(NSNotification *)notification
{
    CGRect frame = [notification.userInfo[UIKeyboardFrameEndUserInfoKey] CGRectValue];
    CGRect converted = [self.view convertRect:frame fromView:nil];
    CGFloat overlap = MAX(0.0, self.view.bounds.size.height - converted.origin.y);
    CGFloat bottomInset = MAX(0.0, overlap - OTBottomInset());
    self.scrollView.contentInset = UIEdgeInsetsMake(0, 0, 76.0 + 16.0 + bottomInset, 0);
    self.scrollView.scrollIndicatorInsets = self.scrollView.contentInset;
}

- (void)keyboardWillHide:(NSNotification *)notification
{
    self.scrollView.contentInset = UIEdgeInsetsMake(0, 0, 92.0, 0);
    self.scrollView.scrollIndicatorInsets = self.scrollView.contentInset;
}

#pragma mark - Acciones

- (void)selectDisk
{
    self.selectedSource = (self.selectedSource == OTNewPlaylistSourceDisk) ? OTNewPlaylistSourceNone : OTNewPlaylistSourceDisk;
    [self updateSelectionAppearance];
}

- (void)selectOpenTune
{
    self.selectedSource = (self.selectedSource == OTNewPlaylistSourceOpenTune) ? OTNewPlaylistSourceNone : OTNewPlaylistSourceOpenTune;
    [self updateSelectionAppearance];
}

- (void)updateSelectionAppearance
{
    self.diskCard.chosen = (self.selectedSource == OTNewPlaylistSourceDisk);
    self.openTuneCard.chosen = (self.selectedSource == OTNewPlaylistSourceOpenTune);
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField
{
    [textField resignFirstResponder];
    [self createPlaylist];
    return YES;
}

- (void)handleBack
{
    [self.navigationController popViewControllerAnimated:YES];
}

- (void)createPlaylist
{
    [self.view endEditing:YES];
    NSString *name = [self.nameField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (name.length == 0) {
        name = @"Mi lista";
    }
    OTStore *store = [OTStore sharedStore];
    OTPlaylist *playlist = [store createPlaylistNamed:name];
    playlist.autoDownload = self.autoSwitch.isOn;
    [store savePlaylist:playlist];
    [[NSNotificationCenter defaultCenter] postNotificationName:@"OTLibraryDidChangeNotification" object:nil];

    OTPlaylistDetailViewController *detail = [[OTPlaylistDetailViewController alloc] init];
    detail.playlistId = playlist.playlistId;

    NSMutableArray *stack = [NSMutableArray array];
    if (self.navigationController) {
        [stack addObjectsFromArray:self.navigationController.viewControllers];
        if (stack.lastObject == self) {
            [stack removeLastObject];
        }
    }
    [stack addObject:detail];

    if (self.selectedSource == OTNewPlaylistSourceDisk) {
        OTDiskBrowserViewController *browser = [[OTDiskBrowserViewController alloc] init];
        browser.playlistId = playlist.playlistId;
        __weak typeof(detail) weakDetail = detail;
        browser.onItemsAdded = ^(NSInteger addedCount) {
            __strong typeof(weakDetail) strongDetail = weakDetail;
            if (!strongDetail) {
                return;
            }
            [strongDetail.navigationController popToViewController:strongDetail animated:YES];
            NSString *message = addedCount == 1
                ? @"1 archivo añadido a la lista"
                : [NSString stringWithFormat:@"%ld archivos añadidos a la lista", (long)addedCount];
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{
                [OTTheme showToast:message inView:strongDetail.view];
            });
        };
        [stack addObject:browser];
    } else if (self.selectedSource == OTNewPlaylistSourceOpenTune) {
        OTAddMusicViewController *add = [[OTAddMusicViewController alloc] init];
        add.playlistId = playlist.playlistId;
        [stack addObject:add];
    }

    if (self.navigationController) {
        [self.navigationController setViewControllers:stack animated:YES];
    }
}

@end
