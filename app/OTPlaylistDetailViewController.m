//
//  OTPlaylistDetailViewController.m
//  OpenTune 9
//

#import "OTPlaylistDetailViewController.h"
#import "OTTheme.h"
#import "OTStore.h"
#import "OTPlayer.h"
#import "OTDownloads.h"
#import "OTComponents.h"
#import "OTRootViewController.h"
#import "OTLocalMedia.h"
#import "OTDiskBrowserViewController.h"
#import "OTAddMusicViewController.h"
#import "OTArtworkLookup.h"

#import <QuartzCore/QuartzCore.h>
#import <math.h>

#pragma mark - Cabecera de la lista

@interface OTPlaylistHeaderView : UIView
@property (nonatomic, strong) UIView *coverContainer;
@property (nonatomic, strong) OTMosaicView *mosaicView;
@property (nonatomic, strong) UIImageView *coverIcon;
@property (nonatomic, strong) UIView *badgeView;
@property (nonatomic, strong) UIImageView *badgeIcon;
@property (nonatomic, strong) UILabel *badgeLabel;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *statsLabel;
@property (nonatomic, strong) UIButton *playButton;
@property (nonatomic, strong) UIButton *shuffleButton;
@property (nonatomic, strong) UIButton *addButton;
@property (nonatomic, strong) UILabel *shuffleLabel;
@property (nonatomic, strong) UILabel *addLabel;
@property (nonatomic, strong) UIView *searchBackground;
@property (nonatomic, strong) UITextField *searchField;
@property (nonatomic, strong) OTChipsView *chipsView;
- (CGFloat)preferredHeightForWidth:(CGFloat)width;
- (void)setMosaicURLs:(NSArray<NSString *> *)urls;
@end

@implementation OTPlaylistHeaderView

- (instancetype)initWithFrame:(CGRect)frame
{
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = [OTTheme background];

        _coverContainer = [[UIView alloc] initWithFrame:CGRectZero];
        _coverContainer.backgroundColor = [OTTheme surfaceHigh];
        _coverContainer.layer.cornerRadius = 22.0;
        _coverContainer.clipsToBounds = YES;
        [self addSubview:_coverContainer];

        _mosaicView = [[OTMosaicView alloc] initWithFrame:CGRectZero];
        _mosaicView.hidden = YES;
        [_coverContainer addSubview:_mosaicView];

        _coverIcon = [[UIImageView alloc] initWithFrame:CGRectZero];
        _coverIcon.image = [OTTheme icon:OTIconMusicNote size:54];
        _coverIcon.tintColor = [OTTheme outline];
        _coverIcon.contentMode = UIViewContentModeScaleAspectFit;
        [_coverContainer addSubview:_coverIcon];

        _badgeView = [[UIView alloc] initWithFrame:CGRectZero];
        _badgeView.backgroundColor = [OTTheme surfaceHigh];
        _badgeView.layer.cornerRadius = 14.0;
        [self addSubview:_badgeView];

        _badgeIcon = [[UIImageView alloc] initWithFrame:CGRectZero];
        _badgeIcon.image = [OTTheme icon:OTIconPlaylist size:14];
        _badgeIcon.tintColor = [OTTheme primary];
        _badgeIcon.contentMode = UIViewContentModeScaleAspectFit;
        [_badgeView addSubview:_badgeIcon];

        _badgeLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _badgeLabel.font = [OTTheme labelSmall];
        _badgeLabel.textColor = [OTTheme secondaryText];
        _badgeLabel.text = @"Lista local";
        [_badgeView addSubview:_badgeLabel];

        _titleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _titleLabel.font = [OTTheme headlineMedium];
        _titleLabel.textColor = [OTTheme text];
        _titleLabel.textAlignment = NSTextAlignmentCenter;
        _titleLabel.numberOfLines = 2;
        [self addSubview:_titleLabel];

        _statsLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _statsLabel.font = [OTTheme bodyMedium];
        _statsLabel.textColor = [OTTheme secondaryText];
        _statsLabel.textAlignment = NSTextAlignmentCenter;
        _statsLabel.numberOfLines = 2;
        [self addSubview:_statsLabel];

        _playButton = OTPillButton(@"Reproducir", OTIconPlay, YES);
        _playButton.layer.cornerRadius = 24.0;
        [self addSubview:_playButton];

        _shuffleButton = OTRoundButton(OTIconShuffle, 22);
        _shuffleButton.layer.cornerRadius = 25.0;
        [self addSubview:_shuffleButton];

        _shuffleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _shuffleLabel.font = [OTTheme labelMedium];
        _shuffleLabel.textColor = [OTTheme secondaryText];
        _shuffleLabel.textAlignment = NSTextAlignmentCenter;
        _shuffleLabel.text = @"Aleatorio";
        [self addSubview:_shuffleLabel];

        _addButton = OTRoundButton(OTIconPlus, 24);
        _addButton.layer.cornerRadius = 25.0;
        [self addSubview:_addButton];

        _addLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _addLabel.font = [OTTheme labelMedium];
        _addLabel.textColor = [OTTheme secondaryText];
        _addLabel.textAlignment = NSTextAlignmentCenter;
        _addLabel.text = @"Añadir música";
        [self addSubview:_addLabel];

        _searchBackground = [[UIView alloc] initWithFrame:CGRectZero];
        _searchBackground.backgroundColor = [OTTheme surfaceContainer];
        _searchBackground.layer.cornerRadius = 23.0;
        _searchBackground.layer.borderWidth = 1.0;
        _searchBackground.layer.borderColor = [OTTheme cardBorder].CGColor;
        [self addSubview:_searchBackground];

        UIImageView *searchIcon = [[UIImageView alloc] initWithFrame:CGRectMake(16.0, 12.0, 20.0, 20.0)];
        searchIcon.image = [OTTheme icon:OTIconSearch size:20];
        searchIcon.tintColor = [OTTheme secondaryText];
        searchIcon.contentMode = UIViewContentModeScaleAspectFit;
        [_searchBackground addSubview:searchIcon];

        _searchField = [[UITextField alloc] initWithFrame:CGRectZero];
        _searchField.font = [OTTheme bodyLarge];
        _searchField.textColor = [OTTheme text];
        _searchField.tintColor = [OTTheme primary];
        _searchField.attributedPlaceholder =
            [[NSAttributedString alloc] initWithString:@"Buscar en esta lista"
                                            attributes:@{NSForegroundColorAttributeName: [OTTheme outline]}];
        _searchField.returnKeyType = UIReturnKeySearch;
        _searchField.clearButtonMode = UITextFieldViewModeWhileEditing;
        _searchField.autocorrectionType = UITextAutocorrectionTypeNo;
        _searchField.autocapitalizationType = UITextAutocapitalizationTypeNone;
        [_searchBackground addSubview:_searchField];

        _chipsView = [[OTChipsView alloc] initWithFrame:CGRectZero];
        [_chipsView setTitles:@[@"Todas", @"Locales", @"Descargadas", @"Pendientes"]
                         icons:@[@(-1), @(OTIconFolder), @(OTIconDownload), @(OTIconClock)]
                 selectedIndex:0];
        [self addSubview:_chipsView];
    }
    return self;
}

- (CGFloat)preferredHeightForWidth:(CGFloat)width
{
    (void)width;
    return 486.0;
}

- (void)setMosaicURLs:(NSArray<NSString *> *)urls
{
    if (urls.count == 0) {
        self.mosaicView.hidden = YES;
        self.coverIcon.hidden = NO;
    } else {
        self.mosaicView.hidden = NO;
        self.coverIcon.hidden = YES;
        [self.mosaicView setImageURLs:urls];
    }
}

- (void)layoutSubviews
{
    [super layoutSubviews];
    CGFloat width = self.bounds.size.width;

    CGFloat coverSize = 150.0;
    self.coverContainer.frame = CGRectMake((width - coverSize) / 2.0, 8.0, coverSize, coverSize);
    self.mosaicView.frame = self.coverContainer.bounds;
    self.coverIcon.frame = CGRectMake((coverSize - 58.0) / 2.0, (coverSize - 58.0) / 2.0, 58.0, 58.0);

    CGFloat badgeWidth = 108.0;
    self.badgeView.frame = CGRectMake((width - badgeWidth) / 2.0, 168.0, badgeWidth, 28.0);
    self.badgeIcon.frame = CGRectMake(12.0, 7.0, 14.0, 14.0);
    self.badgeLabel.frame = CGRectMake(31.0, 0, badgeWidth - 40.0, 28.0);

    self.titleLabel.frame = CGRectMake(24.0, 204.0, width - 48.0, 42.0);
    self.statsLabel.frame = CGRectMake(24.0, 248.0, width - 48.0, 24.0);

    CGFloat actionsY = 286.0;
    CGFloat side = 20.0;
    CGFloat playWidth = MIN(210.0, (width - side * 2.0) * 0.44);
    self.playButton.frame = CGRectMake(side, actionsY, playWidth, 48.0);
    CGFloat remaining = width - side - (side + playWidth);
    CGFloat circleSize = 50.0;
    CGFloat shuffleCenter = side + playWidth + remaining * 0.26;
    CGFloat addCenter = side + playWidth + remaining * 0.72;
    self.shuffleButton.frame = CGRectMake(shuffleCenter - circleSize / 2.0, actionsY - 1.0, circleSize, circleSize);
    self.shuffleLabel.frame = CGRectMake(shuffleCenter - 50.0, actionsY + 52.0, 100.0, 18.0);
    self.addButton.frame = CGRectMake(addCenter - circleSize / 2.0, actionsY - 1.0, circleSize, circleSize);
    self.addLabel.frame = CGRectMake(addCenter - 55.0, actionsY + 52.0, 110.0, 18.0);

    self.searchBackground.frame = CGRectMake(16.0, 374.0, width - 32.0, 46.0);
    self.searchField.frame = CGRectMake(48.0, 0, width - 32.0 - 48.0 - 40.0, 46.0);

    self.chipsView.frame = CGRectMake(0, 430.0, width, 44.0);
}

@end

#pragma mark - Celda de pista

@interface OTPlaylistTrackCell : UITableViewCell
@property (nonatomic, strong) UIView *cardView;
@property (nonatomic, strong) OTImageView *artworkView;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *subtitleLabel;
@property (nonatomic, strong) UILabel *durationLabel;
@property (nonatomic, strong) UILabel *progressLabel;
@property (nonatomic, strong) UIImageView *statusView;
@property (nonatomic, strong) UIButton *moreButton;
@property (nonatomic, strong) UIView *progressTrack;
@property (nonatomic, strong) UIView *progressFill;
@property (nonatomic, strong) UIView *selectionCircle;
@property (nonatomic, strong) UIImageView *selectionCheck;
@property (nonatomic, strong) OTItem *item;
@property (nonatomic, assign) BOOL currentTrack;
@property (nonatomic, copy) void (^moreHandler)(OTItem *item);
- (void)configureWithItem:(OTItem *)item current:(BOOL)current downloading:(BOOL)downloading progress:(double)progress;
- (void)updateProgress:(double)progress;
- (void)setSelectionMode:(BOOL)selectionMode selected:(BOOL)selected;
@end

@implementation OTPlaylistTrackCell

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

        _durationLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _durationLabel.font = [OTTheme labelMedium];
        _durationLabel.textColor = [OTTheme secondaryText];
        _durationLabel.textAlignment = NSTextAlignmentRight;
        [_cardView addSubview:_durationLabel];

        _progressLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _progressLabel.font = [OTTheme labelSmall];
        _progressLabel.textColor = [OTTheme primary];
        _progressLabel.textAlignment = NSTextAlignmentRight;
        _progressLabel.hidden = YES;
        [_cardView addSubview:_progressLabel];

        _statusView = [[UIImageView alloc] initWithFrame:CGRectZero];
        _statusView.contentMode = UIViewContentModeScaleAspectFit;
        [_cardView addSubview:_statusView];

        _moreButton = [UIButton buttonWithType:UIButtonTypeCustom];
        [_moreButton setImage:[OTTheme icon:OTIconMoreVert size:20] forState:UIControlStateNormal];
        _moreButton.tintColor = [OTTheme secondaryText];
        [_moreButton addTarget:self action:@selector(handleMore) forControlEvents:UIControlEventTouchUpInside];
        [_cardView addSubview:_moreButton];

        _selectionCircle = [[UIView alloc] initWithFrame:CGRectZero];
        _selectionCircle.layer.cornerRadius = 12.0;
        _selectionCircle.layer.borderWidth = 2.0;
        _selectionCircle.layer.borderColor = [OTTheme outline].CGColor;
        _selectionCircle.hidden = YES;
        _selectionCircle.userInteractionEnabled = NO;
        [_cardView addSubview:_selectionCircle];

        _selectionCheck = [[UIImageView alloc] initWithFrame:CGRectZero];
        _selectionCheck.image = [OTTheme icon:OTIconCheck size:15 weight:2.4];
        _selectionCheck.tintColor = [OTTheme onPrimary];
        _selectionCheck.contentMode = UIViewContentModeCenter;
        _selectionCheck.hidden = YES;
        [_selectionCircle addSubview:_selectionCheck];

        _progressTrack = [[UIView alloc] initWithFrame:CGRectZero];
        _progressTrack.backgroundColor = [OTTheme surfaceHighest];
        _progressTrack.layer.cornerRadius = 1.5;
        _progressTrack.clipsToBounds = YES;
        _progressTrack.hidden = YES;
        [_cardView addSubview:_progressTrack];

        _progressFill = [[UIView alloc] initWithFrame:CGRectZero];
        _progressFill.backgroundColor = [OTTheme primary];
        _progressFill.layer.cornerRadius = 1.5;
        [_progressTrack addSubview:_progressFill];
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
    self.artworkView.frame = CGRectMake(12.0, (cardH - 48.0) / 2.0, 48.0, 48.0);
    self.moreButton.frame = CGRectMake(cardW - 40.0, (cardH - 34.0) / 2.0, 34.0, 34.0);
    self.selectionCircle.frame = CGRectMake(cardW - 35.0, (cardH - 24.0) / 2.0, 24.0, 24.0);
    self.selectionCheck.frame = self.selectionCircle.bounds;
    self.durationLabel.frame = CGRectMake(cardW - 92.0, (cardH - 18.0) / 2.0, 44.0, 18.0);
    self.statusView.frame = CGRectMake(cardW - 126.0, (cardH - 22.0) / 2.0, 22.0, 22.0);
    self.progressLabel.frame = CGRectMake(cardW - 224.0, cardH / 2.0 - 9.0, 102.0, 18.0);
    self.titleLabel.frame = CGRectMake(72.0, 11.0, cardW - 72.0 - 48.0, 21.0);
    self.subtitleLabel.frame = CGRectMake(72.0, cardH - 31.0, cardW - 72.0 - 150.0, 18.0);
    self.progressTrack.frame = CGRectMake(72.0, cardH - 8.0, cardW - 72.0 - 46.0, 3.0);
    [self layoutProgressFill];
}

- (void)layoutProgressFill
{
    CGFloat progress = self.progressFill.tag;
    (void)progress;
}

- (void)handleMore
{
    if (self.moreHandler && self.item) {
        self.moreHandler(self.item);
    }
}

- (void)configureWithItem:(OTItem *)item current:(BOOL)current downloading:(BOOL)downloading progress:(double)progress
{
    self.item = item;
    self.currentTrack = current;
    self.titleLabel.text = item.title;
    self.titleLabel.textColor = current ? [OTTheme primary] : [OTTheme text];
    NSString *subtitle = [item displaySubtitle];
    if (subtitle.length == 0) {
        subtitle = item.isLocalFile ? @"Archivo local" : @"OpenTune";
    }
    self.subtitleLabel.text = subtitle;

    NSString *duration = item.durationText;
    if (duration.length == 0 && item.duration > 0) {
        duration = [OTLocalMedia formattedClock:(double)item.duration];
    }
    self.durationLabel.text = duration ?: @"";

    UIImage *placeholder = [OTTheme musicPlaceholder:48];
    if (item.thumbnailURL.length > 0) {
        [self.artworkView setImageURL:item.thumbnailURL size:96.0 placeholder:placeholder];
    } else {
        [self.artworkView cancelLoading];
        self.artworkView.image = placeholder;
    }

    if (current) {
        self.cardView.layer.borderColor = [OTTheme primary].CGColor;
        self.cardView.backgroundColor = [OTTheme surfaceHigh];
    } else {
        self.cardView.layer.borderColor = [OTTheme cardBorder].CGColor;
        self.cardView.backgroundColor = [OTTheme surface];
    }

    self.progressLabel.hidden = !downloading;
    self.progressTrack.hidden = !downloading;
    self.statusView.hidden = downloading || item.isLocalFile;

    if (downloading) {
        self.progressLabel.text = [NSString stringWithFormat:@"Descargando… %ld%%",
                                   (long)llround(MAX(0.0, MIN(1.0, progress)) * 100.0)];
        self.statusView.image = nil;
    } else if (item.isLocalFile) {
        self.statusView.image = nil;
    } else if ([[OTStore sharedStore] isDownloaded:item]) {
        self.statusView.image = [OTTheme icon:OTIconCheck size:20 weight:2.2];
        self.statusView.tintColor = [OTTheme tertiary];
    } else {
        self.statusView.image = [OTTheme icon:OTIconDownload size:20];
        self.statusView.tintColor = [OTTheme secondaryText];
    }
    [self updateProgress:progress];
}

- (void)setSelectionMode:(BOOL)selectionMode selected:(BOOL)selected
{
    self.selectionCircle.hidden = !selectionMode;
    self.selectionCheck.hidden = !(selectionMode && selected);
    self.moreButton.hidden = selectionMode;
    self.selectionCircle.backgroundColor = selected ? [OTTheme primary] : [UIColor clearColor];
    self.selectionCircle.layer.borderColor = (selected ? [OTTheme primary] : [OTTheme outline]).CGColor;
    if (selectionMode && selected) {
        self.cardView.layer.borderColor = [OTTheme primary].CGColor;
        self.cardView.backgroundColor = [OTTheme surfaceHigh];
    } else if (self.currentTrack) {
        self.cardView.layer.borderColor = [OTTheme primary].CGColor;
        self.cardView.backgroundColor = [OTTheme surfaceHigh];
    } else {
        self.cardView.layer.borderColor = [OTTheme cardBorder].CGColor;
        self.cardView.backgroundColor = [OTTheme surface];
    }
}

- (void)updateProgress:(double)progress
{
    CGFloat clamped = MAX(0.0, MIN(1.0, progress));
    if (self.progressLabel.superview) {
        self.progressLabel.text = [NSString stringWithFormat:@"Descargando… %ld%%",
                                   (long)llround(clamped * 100.0)];
        [self.progressLabel.superview setNeedsLayout];
    }
    [self setNeedsLayout];
    [self layoutIfNeeded];
    CGFloat trackWidth = self.progressTrack.bounds.size.width;
    CGRect frame = self.progressFill.frame;
    frame.size.width = trackWidth * clamped;
    frame.size.height = self.progressTrack.bounds.size.height;
    self.progressFill.frame = frame;
}

@end

#pragma mark - Progreso de portadas

@interface OTArtworkProgressView : UIView
@property (nonatomic, strong) CAShapeLayer *trackLayer;
@property (nonatomic, strong) CAShapeLayer *progressLayer;
@property (nonatomic, strong) UILabel *percentLabel;
@property (nonatomic, assign) CGFloat progress;
- (void)setProgress:(CGFloat)progress animated:(BOOL)animated;
@end

@implementation OTArtworkProgressView

- (instancetype)initWithFrame:(CGRect)frame
{
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = [OTTheme surfaceHigh];
        self.layer.cornerRadius = frame.size.width / 2.0;
        self.layer.borderWidth = 1.0;
        self.layer.borderColor = [OTTheme cardBorder].CGColor;
        self.layer.shadowColor = [UIColor blackColor].CGColor;
        self.layer.shadowOpacity = 0.30;
        self.layer.shadowRadius = 8.0;
        self.layer.shadowOffset = CGSizeMake(0, 3);

        _trackLayer = [CAShapeLayer layer];
        _trackLayer.fillColor = [UIColor clearColor].CGColor;
        _trackLayer.strokeColor = [OTTheme surfaceHighest].CGColor;
        _trackLayer.lineWidth = 4.0;
        [self.layer addSublayer:_trackLayer];

        _progressLayer = [CAShapeLayer layer];
        _progressLayer.fillColor = [UIColor clearColor].CGColor;
        _progressLayer.strokeColor = [OTTheme primary].CGColor;
        _progressLayer.lineWidth = 4.0;
        _progressLayer.lineCap = kCALineCapRound;
        _progressLayer.strokeStart = 0.0;
        _progressLayer.strokeEnd = 0.0;
        [self.layer addSublayer:_progressLayer];

        _percentLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _percentLabel.font = [OTTheme font:12.0 weight:UIFontWeightBold];
        _percentLabel.textColor = [OTTheme text];
        _percentLabel.textAlignment = NSTextAlignmentCenter;
        _percentLabel.text = @"0%";
        [self addSubview:_percentLabel];
    }
    return self;
}

- (void)layoutSubviews
{
    [super layoutSubviews];
    CGFloat side = MIN(self.bounds.size.width, self.bounds.size.height);
    CGFloat radius = (side - 12.0) / 2.0;
    UIBezierPath *path = [UIBezierPath bezierPathWithArcCenter:CGPointMake(CGRectGetMidX(self.bounds),
                                                                           CGRectGetMidY(self.bounds))
                                                         radius:radius
                                                     startAngle:-M_PI_2
                                                       endAngle:3.0 * M_PI_2
                                                      clockwise:YES];
    self.trackLayer.frame = self.bounds;
    self.trackLayer.path = path.CGPath;
    self.progressLayer.frame = self.bounds;
    self.progressLayer.path = path.CGPath;
    self.percentLabel.frame = self.bounds;
}

- (void)setProgress:(CGFloat)progress animated:(BOOL)animated
{
    CGFloat clamped = MAX(0.0, MIN(1.0, progress));
    self.progress = clamped;
    self.percentLabel.text = [NSString stringWithFormat:@"%ld%%",
                              (long)llround(clamped * 100.0)];
    [self.progressLayer removeAnimationForKey:@"ot.spin"];
    if (clamped <= 0.001) {
        // Mientras no hay ningun tramo completado, un arco gira como indicador
        // de carga; en cuanto llega el primer resultado pasa a ser un anillo
        // de progreso con su porcentaje.
        self.progressLayer.strokeEnd = 0.24;
        CABasicAnimation *spin = [CABasicAnimation animationWithKeyPath:@"transform.rotation.z"];
        spin.fromValue = @(0.0);
        spin.toValue = @(2.0 * M_PI);
        spin.duration = 1.1;
        spin.repeatCount = HUGE_VALF;
        [self.progressLayer addAnimation:spin forKey:@"ot.spin"];
        return;
    }
    CGFloat previous = self.progressLayer.presentationLayer ?
        ((CAShapeLayer *)self.progressLayer.presentationLayer).strokeEnd : 0.0;
    self.progressLayer.strokeEnd = clamped;
    if (animated) {
        CABasicAnimation *ring = [CABasicAnimation animationWithKeyPath:@"strokeEnd"];
        ring.fromValue = @(previous);
        ring.toValue = @(clamped);
        ring.duration = 0.22;
        ring.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];
        [self.progressLayer addAnimation:ring forKey:@"ot.progress"];
    }
}

@end

#pragma mark - Controlador

@interface OTPlaylistDetailViewController () <UITableViewDataSource, UITableViewDelegate, UITextFieldDelegate>
@property (nonatomic, strong) OTPlaylist *playlist;
@property (nonatomic, strong) OTPlaylistHeaderView *headerView;

@property (nonatomic, strong) UIView *topBar;
@property (nonatomic, strong) UIButton *backButton;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UIButton *moreButton;
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) OTEmptyView *emptyFooterView;

@property (nonatomic, strong) NSArray<OTItem *> *filteredItems;
@property (nonatomic, strong) NSArray<NSNumber *> *filteredOriginalIndices;
@property (nonatomic, copy) NSString *searchQuery;
@property (nonatomic, assign) NSInteger filterIndex;
@property (nonatomic, strong) NSMutableDictionary<NSString *, NSNumber *> *progressByItemId;
@property (nonatomic, assign) CGFloat lastHeaderWidth;
@property (nonatomic, assign) BOOL artworkLookupRunning;
@property (nonatomic, assign) BOOL selectionMode;
@property (nonatomic, strong) NSMutableIndexSet *selectedIndices;
@property (nonatomic, strong) UIButton *selectionActionButton;
@property (nonatomic, strong) OTArtworkProgressView *artworkProgressView;
@end

@implementation OTPlaylistDetailViewController

- (instancetype)init
{
    self = [super init];
    if (self) {
        _filteredItems = @[];
        _filteredOriginalIndices = @[];
        _progressByItemId = [NSMutableDictionary dictionary];
        _selectedIndices = [NSMutableIndexSet indexSet];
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
    [self buildTable];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(handleLibraryChange)
                                                 name:@"OTLibraryDidChangeNotification"
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(handleDownloadsChange:)
                                                 name:OTDownloadsDidChangeNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(handlePlayerTrackChange)
                                                 name:OTPlayerTrackDidChangeNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(updateBottomInset)
                                                 name:OTBottomInsetDidChangeNotification
                                               object:nil];

    [self reloadFromStore];
}

- (void)viewWillAppear:(BOOL)animated
{
    [super viewWillAppear:animated];
    [self reloadFromStore];
}

- (void)viewDidAppear:(BOOL)animated
{
    [super viewDidAppear:animated];
    if (![[OTStore sharedStore] playlistWithId:self.playlistId] &&
        self.navigationController.topViewController == self) {
        [self.navigationController popViewControllerAnimated:YES];
    }
}

- (void)dealloc
{
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (UIStatusBarStyle)preferredStatusBarStyle
{
    return UIStatusBarStyleLightContent;
}

#pragma mark - UI

- (void)buildTopBar
{
    self.topBar = [[UIView alloc] initWithFrame:CGRectZero];
    self.topBar.backgroundColor = [OTTheme background];
    [self.view addSubview:self.topBar];

    self.backButton = [OTTheme iconButton:OTIconBack size:22 color:[OTTheme text]
                                   target:self action:@selector(handleBack)];
    [self.topBar addSubview:self.backButton];

    self.titleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    self.titleLabel.font = [OTTheme titleLarge];
    self.titleLabel.textColor = [OTTheme text];
    self.titleLabel.textAlignment = NSTextAlignmentCenter;
    self.titleLabel.text = @"Lista";
    [self.topBar addSubview:self.titleLabel];

    self.moreButton = [OTTheme iconButton:OTIconMoreVert size:22 color:[OTTheme text]
                                   target:self action:@selector(showHeaderMenu)];
    [self.topBar addSubview:self.moreButton];

    self.selectionActionButton = [UIButton buttonWithType:UIButtonTypeCustom];
    self.selectionActionButton.backgroundColor = [OTTheme primary];
    self.selectionActionButton.layer.cornerRadius = 20.0;
    [self.selectionActionButton setImage:[OTTheme icon:OTIconMoreHoriz size:24 weight:2.2]
                                forState:UIControlStateNormal];
    self.selectionActionButton.tintColor = [OTTheme onPrimary];
    self.selectionActionButton.accessibilityLabel = @"Acciones de la selección";
    [self.selectionActionButton addTarget:self action:@selector(showSelectionActions)
                         forControlEvents:UIControlEventTouchUpInside];
    self.selectionActionButton.hidden = YES;
    [self.topBar addSubview:self.selectionActionButton];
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
    [self.tableView registerClass:[OTPlaylistTrackCell class] forCellReuseIdentifier:@"OTPlaylistTrackCell"];
    UILongPressGestureRecognizer *longPress =
        [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(handleLongPress:)];
    longPress.minimumPressDuration = 0.45;
    longPress.allowableMovement = 14.0;
    [self.tableView addGestureRecognizer:longPress];
    [self.view addSubview:self.tableView];

    self.artworkProgressView = [[OTArtworkProgressView alloc] initWithFrame:CGRectMake(0, 0, 54.0, 54.0)];
    self.artworkProgressView.hidden = YES;
    [self.view addSubview:self.artworkProgressView];

    self.headerView = [[OTPlaylistHeaderView alloc] initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, 486.0)];
    [self.headerView.playButton addTarget:self action:@selector(playAll) forControlEvents:UIControlEventTouchUpInside];
    [self.headerView.shuffleButton addTarget:self action:@selector(shuffleAll) forControlEvents:UIControlEventTouchUpInside];
    [self.headerView.addButton addTarget:self action:@selector(showAddMusicSheet) forControlEvents:UIControlEventTouchUpInside];
    self.headerView.searchField.delegate = self;
    [self.headerView.searchField addTarget:self action:@selector(searchChanged:)
                          forControlEvents:UIControlEventEditingChanged];
    __weak typeof(self) weakSelf = self;
    self.headerView.chipsView.onSelect = ^(NSInteger index) {
        weakSelf.filterIndex = index;
        [weakSelf applyFiltersAndReload];
    };
    self.tableView.tableHeaderView = self.headerView;

    self.emptyFooterView = [[OTEmptyView alloc] initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, 240.0)];
    self.emptyFooterView.hidden = YES;
    [self.view addSubview:self.emptyFooterView];
}

- (void)viewDidLayoutSubviews
{
    [super viewDidLayoutSubviews];
    CGFloat width = self.view.bounds.size.width;
    CGFloat height = self.view.bounds.size.height;
    CGFloat top = self.topLayoutGuide.length;
    self.topBar.frame = CGRectMake(0, 0, width, top + 56.0);
    self.backButton.frame = CGRectMake(4.0, top + 6.0, 44.0, 44.0);
    self.titleLabel.frame = CGRectMake(56.0, top + 6.0, width - 112.0, 44.0);
    self.moreButton.frame = CGRectMake(width - 48.0, top + 6.0, 44.0, 44.0);
    self.selectionActionButton.frame = CGRectMake(width - 52.0, top + 8.0, 40.0, 40.0);
    self.tableView.frame = CGRectMake(0, top + 56.0, width, height - top - 56.0);
    self.artworkProgressView.frame = CGRectMake(width - 16.0 - 54.0, top + 64.0, 54.0, 54.0);
    [self.view bringSubviewToFront:self.artworkProgressView];
    [self layoutHeaderForWidth:width];
    [self updateBottomInset];
}

- (void)layoutHeaderForWidth:(CGFloat)width
{
    if (fabs(width - self.lastHeaderWidth) < 0.5) {
        return;
    }
    self.lastHeaderWidth = width;
    CGFloat headerHeight = [self.headerView preferredHeightForWidth:width];
    self.headerView.frame = CGRectMake(0, 0, width, headerHeight);
    self.tableView.tableHeaderView = self.headerView;
}

- (void)updateBottomInset
{
    if (!self.isViewLoaded) {
        return;
    }
    self.tableView.contentInset = UIEdgeInsetsMake(0, 0, OTBottomInset(), 0);
    self.tableView.scrollIndicatorInsets = self.tableView.contentInset;
    CGFloat width = self.view.bounds.size.width;
    self.emptyFooterView.frame = CGRectMake(0, 0, width, 250.0);
}

#pragma mark - Datos

- (void)reloadFromStore
{
    self.playlist = [[OTStore sharedStore] playlistWithId:self.playlistId];
    if (!self.playlist) {
        return;
    }
    if ([self adoptExistingArtworkForPlaylist:self.playlist]) {
        [[OTStore sharedStore] savePlaylist:self.playlist];
    }
    [self applyFiltersAndReload];
}

- (void)handleLibraryChange
{
    self.playlist = [[OTStore sharedStore] playlistWithId:self.playlistId];
    if (self.playlist && [self adoptExistingArtworkForPlaylist:self.playlist]) {
        [[OTStore sharedStore] savePlaylist:self.playlist];
    }
    [self applyFiltersAndReload];
}

- (BOOL)hasArtworkForItem:(OTItem *)item
{
    if (!item) {
        return NO;
    }
    if (item.thumbnailURL.length > 0) {
        return YES;
    }
    if (item.isLocalFile && item.localPath.length > 0) {
        NSString *lookupPath = [OTLocalMedia lookupArtworkPathForPath:item.localPath];
        return lookupPath.length > 0 && [[NSFileManager defaultManager] fileExistsAtPath:lookupPath];
    }
    return NO;
}

- (BOOL)adoptExistingArtworkForPlaylist:(OTPlaylist *)playlist
{
    BOOL changed = NO;
    for (OTItem *item in playlist.items) {
        if (!item.isLocalFile || item.thumbnailURL.length > 0 || item.localPath.length == 0) {
            continue;
        }
        if (![[NSFileManager defaultManager] fileExistsAtPath:item.localPath]) {
            continue;
        }
        NSString *lookupPath = [OTLocalMedia lookupArtworkPathForPath:item.localPath];
        if (lookupPath.length > 0 && [[NSFileManager defaultManager] fileExistsAtPath:lookupPath]) {
            item.thumbnailURL = [[NSURL fileURLWithPath:lookupPath] absoluteString];
            changed = YES;
        }
    }
    return changed;
}

- (void)applyFiltersAndReload
{
    OTPlaylist *playlist = self.playlist;
    if (!playlist) {
        self.filteredItems = @[];
        self.filteredOriginalIndices = @[];
        [self.tableView reloadData];
        [self updateHeader];
        [self updateSelectionBar];
        return;
    }
    NSString *query = [self.searchQuery stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    OTStore *store = [OTStore sharedStore];
    NSMutableArray<OTItem *> *result = [NSMutableArray array];
    NSMutableArray<NSNumber *> *originalIndices = [NSMutableArray array];
    for (NSUInteger itemIndex = 0; itemIndex < playlist.items.count; itemIndex++) {
        OTItem *item = playlist.items[itemIndex];
        BOOL local = item.isLocalFile;
        BOOL downloaded = local ? [[NSFileManager defaultManager] fileExistsAtPath:item.localPath] : [store isDownloaded:item];
        if (self.filterIndex == 1 && !local) {
            continue;
        }
        if (self.filterIndex == 2 && (local || !downloaded)) {
            continue;
        }
        if (self.filterIndex == 3 && (local || downloaded)) {
            continue;
        }
        if (query.length > 0) {
            NSMutableString *haystack = [NSMutableString string];
            if (item.title) [haystack appendFormat:@"%@ ", item.title];
            if (item.artistsText) [haystack appendFormat:@"%@ ", item.artistsText];
            if (item.albumText) [haystack appendFormat:@"%@ ", item.albumText];
            if (item.subtitle) [haystack appendFormat:@"%@ ", item.subtitle];
            if (item.localPath) [haystack appendFormat:@"%@ ", [item.localPath lastPathComponent]];
            if ([haystack rangeOfString:query options:NSCaseInsensitiveSearch].location == NSNotFound) {
                continue;
            }
        }
        [result addObject:item];
        [originalIndices addObject:@(itemIndex)];
    }
    self.filteredItems = result;
    self.filteredOriginalIndices = originalIndices;

    if (self.selectionMode) {
        NSMutableIndexSet *valid = [NSMutableIndexSet indexSet];
        NSUInteger totalItems = playlist.items.count;
        [self.selectedIndices enumerateIndexesUsingBlock:^(NSUInteger idx, BOOL *stop) {
            if (idx < totalItems) {
                [valid addIndex:idx];
            }
        }];
        self.selectedIndices = valid;
    }

    [self updateHeader];
    [self updateSelectionBar];
    [self updateEmptyFooter];
    [self.tableView reloadData];
}

- (void)updateHeader
{
    OTPlaylist *playlist = self.playlist;
    if (!playlist) {
        return;
    }
    self.headerView.titleLabel.text = playlist.name;
    NSUInteger total = playlist.items.count;
    NSUInteger downloaded = 0;
    double totalDuration = 0;
    NSMutableArray<NSString *> *mosaic = [NSMutableArray array];
    for (OTItem *item in playlist.items) {
        if (item.duration > 0) {
            totalDuration += item.duration;
        }
        if (item.isLocalFile) {
            if ([[NSFileManager defaultManager] fileExistsAtPath:item.localPath]) {
                downloaded++;
            }
        } else if ([[OTStore sharedStore] isDownloaded:item]) {
            downloaded++;
        }
        if (item.thumbnailURL.length > 0 && mosaic.count < 4) {
            [mosaic addObject:item.thumbnailURL];
        }
    }
    NSMutableArray<NSString *> *parts = [NSMutableArray array];
    [parts addObject:[NSString stringWithFormat:@"%lu %@", (unsigned long)total, total == 1 ? @"canción" : @"canciones"]];
    [parts addObject:[NSString stringWithFormat:@"%lu %@", (unsigned long)downloaded, downloaded == 1 ? @"descargada" : @"descargadas"]];
    NSString *durationText = [OTLocalMedia formattedTotalDuration:totalDuration];
    if (durationText.length > 0) {
        [parts addObject:durationText];
    }
    self.headerView.statsLabel.text = [parts componentsJoinedByString:@" · "];
    [self.headerView setMosaicURLs:mosaic];
}

- (void)updateEmptyFooter
{
    if (self.filteredItems.count > 0 || !self.playlist) {
        self.emptyFooterView.hidden = YES;
        self.tableView.tableFooterView = nil;
        return;
    }
    BOOL hasTracks = self.playlist.items.count > 0;
    NSString *title = hasTracks ? @"Sin resultados" : @"Lista vacía";
    NSString *subtitle = hasTracks
        ? @"Prueba con otra búsqueda o cambia el filtro."
        : @"Añade archivos de tu iPad o canciones de OpenTune para empezar.";
    __weak typeof(self) weakSelf = self;
    [self.emptyFooterView configureWithIcon:(hasTracks ? OTIconSearch : OTIconPlaylist)
                                      title:title
                                   subtitle:subtitle
                                actionTitle:(hasTracks ? nil : @"Añadir música")
                                     action:^{
        if (!hasTracks) {
            [weakSelf showAddMusicSheet];
        }
    }];
    self.emptyFooterView.hidden = NO;
    CGFloat width = self.view.bounds.size.width;
    self.emptyFooterView.frame = CGRectMake(0, 0, width, 250.0);
    self.tableView.tableFooterView = self.emptyFooterView;
}

#pragma mark - Tabla

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    return self.filteredItems.count;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath
{
    return 80.0;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    OTPlaylistTrackCell *cell = [tableView dequeueReusableCellWithIdentifier:@"OTPlaylistTrackCell" forIndexPath:indexPath];
    OTItem *item = self.filteredItems[indexPath.row];
    BOOL current = [self isCurrentItem:item];
    BOOL downloading = [[OTDownloads sharedDownloads] isDownloadingItem:item];
    double progress = [self.progressByItemId[item.itemId ?: @""] doubleValue];
    [cell configureWithItem:item current:current downloading:downloading progress:progress];
    NSInteger originalIndex = [self originalIndexForFilteredRow:indexPath.row];
    BOOL selected = originalIndex != NSNotFound && [self.selectedIndices containsIndex:(NSUInteger)originalIndex];
    [cell setSelectionMode:self.selectionMode selected:selected];
    __weak typeof(self) weakSelf = self;
    __weak OTPlaylistTrackCell *weakCell = cell;
    cell.moreHandler = ^(OTItem *selected) {
        [weakSelf showMenuForItem:selected sourceView:weakCell.moreButton];
    };
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.row >= (NSInteger)self.filteredItems.count) {
        return;
    }
    NSInteger originalIndex = [self originalIndexForFilteredRow:indexPath.row];
    if (originalIndex == NSNotFound) {
        return;
    }
    if (self.selectionMode) {
        if ([self.selectedIndices containsIndex:(NSUInteger)originalIndex]) {
            [self.selectedIndices removeIndex:(NSUInteger)originalIndex];
        } else {
            [self.selectedIndices addIndex:(NSUInteger)originalIndex];
        }
        [self updateSelectionBar];
        [tableView reloadRowsAtIndexPaths:@[indexPath] withRowAnimation:UITableViewRowAnimationNone];
        return;
    }
    [self playPlaylistItemAtIndex:originalIndex];
}

- (BOOL)tableView:(UITableView *)tableView canEditRowAtIndexPath:(NSIndexPath *)indexPath
{
    return YES;
}

- (void)tableView:(UITableView *)tableView commitEditingStyle:(UITableViewCellEditingStyle)editingStyle forRowAtIndexPath:(NSIndexPath *)indexPath
{
    if (editingStyle != UITableViewCellEditingStyleDelete) {
        return;
    }
    if (indexPath.row >= (NSInteger)self.filteredItems.count) {
        return;
    }
    NSInteger originalIndex = [self originalIndexForFilteredRow:indexPath.row];
    if (originalIndex != NSNotFound) {
        [[OTStore sharedStore] removeItemsAtIndexes:[NSIndexSet indexSetWithIndex:(NSUInteger)originalIndex]
                                 fromPlaylistWithId:self.playlistId];
        [[NSNotificationCenter defaultCenter] postNotificationName:@"OTLibraryDidChangeNotification" object:nil];
        [self reloadFromStore];
        [OTTheme showToast:@"Quitado de la lista" inView:self.view];
        return;
    }
    OTItem *item = self.filteredItems[indexPath.row];
    [[OTStore sharedStore] removeItem:item fromPlaylistWithId:self.playlistId];
    [[NSNotificationCenter defaultCenter] postNotificationName:@"OTLibraryDidChangeNotification" object:nil];
    [self reloadFromStore];
    [OTTheme showToast:@"Quitado de la lista" inView:self.view];
}

#pragma mark - Reproduccion

- (BOOL)isCurrentItem:(OTItem *)item
{
    OTItem *current = [OTPlayer sharedPlayer].currentItem;
    return current != nil && item.itemId.length > 0 && [current.itemId isEqualToString:item.itemId];
}

- (NSArray<OTItem *> *)playableItemsFrom:(NSArray<OTItem *> *)items
{
    NSMutableArray<OTItem *> *playable = [NSMutableArray array];
    for (OTItem *item in items) {
        if (item.isPlayable) {
            [playable addObject:item];
        }
    }
    return playable;
}

- (NSArray<OTItem *> *)allPlayableItems
{
    // La busqueda y los filtros solo cambian lo que se ve: la reproduccion
    // siempre sigue la lista original en su orden.
    return [self playableItemsFrom:(self.playlist.items ?: @[])];
}

- (NSInteger)originalIndexForFilteredRow:(NSInteger)row
{
    if (row < 0 || row >= (NSInteger)self.filteredOriginalIndices.count) {
        return NSNotFound;
    }
    return [self.filteredOriginalIndices[row] integerValue];
}

- (NSInteger)originalIndexForItem:(OTItem *)item
{
    NSArray<OTItem *> *items = self.playlist.items ?: @[];
    NSUInteger index = [items indexOfObjectIdenticalTo:item];
    if (index != NSNotFound) {
        return (NSInteger)index;
    }
    for (NSInteger i = 0; i < (NSInteger)items.count; i++) {
        if (item.itemId.length > 0 && [items[i].itemId isEqualToString:item.itemId]) {
            return i;
        }
    }
    return NSNotFound;
}

- (void)playPlaylistItemAtIndex:(NSInteger)originalIndex
{
    NSArray<OTItem *> *items = self.playlist.items ?: @[];
    NSMutableArray<OTItem *> *queue = [NSMutableArray array];
    NSInteger startIndex = NSNotFound;
    for (NSInteger i = 0; i < (NSInteger)items.count; i++) {
        OTItem *entry = items[i];
        if (!entry.isPlayable) {
            continue;
        }
        if (i == originalIndex) {
            startIndex = (NSInteger)queue.count;
        }
        [queue addObject:entry];
    }
    if (startIndex == NSNotFound || queue.count == 0) {
        return;
    }
    [OTPlayer sharedPlayer].shuffle = NO;
    [[OTPlayer sharedPlayer] setQueue:queue startIndex:startIndex];
}

- (void)playAll
{
    NSArray<OTItem *> *items = [self allPlayableItems];
    if (items.count == 0) {
        [OTTheme showToast:@"No hay canciones para reproducir" inView:self.view];
        return;
    }
    [OTPlayer sharedPlayer].shuffle = NO;
    [[OTPlayer sharedPlayer] setQueue:items startIndex:0];
}

- (void)shuffleAll
{
    NSArray<OTItem *> *items = [self allPlayableItems];
    if (items.count == 0) {
        [OTTheme showToast:@"No hay canciones para reproducir" inView:self.view];
        return;
    }
    [OTPlayer sharedPlayer].shuffle = YES;
    NSInteger start = items.count > 1 ? arc4random_uniform((uint32_t)items.count) : 0;
    [[OTPlayer sharedPlayer] setQueue:items startIndex:start];
}

#pragma mark - Añadir musica

- (void)showAddMusicSheet
{
    __weak typeof(self) weakSelf = self;
    NSMutableArray<OTSheetAction *> *actions = [NSMutableArray array];
    [actions addObject:[OTSheetAction actionWithTitle:@"Desde el iPad"
                                                 subtitle:@"Añade una carpeta completa o archivos de música"
                                                   icon:OTIconFolder
                                                handler:^{
        [weakSelf openDiskBrowser];
    }]];
    [actions addObject:[OTSheetAction actionWithTitle:@"Música de OpenTune"
                                                 subtitle:@"Busca canciones y se descargan para escuchar sin conexión"
                                                   icon:OTIconMusicNote
                                                handler:^{
        [weakSelf openAddMusic];
    }]];
    [actions addObject:[OTSheetAction actionWithTitle:@"Cancelar" icon:OTIconClose handler:nil]];
    OTSheetViewController *sheet = [OTSheetViewController sheetWithTitle:@"Añadir música"
                                                                subtitle:self.playlist.name
                                                                 actions:actions];
    [sheet presentFrom:self];
}

- (void)openDiskBrowser
{
    OTDiskBrowserViewController *browser = [[OTDiskBrowserViewController alloc] init];
    browser.playlistId = self.playlistId;
    __weak typeof(self) weakSelf = self;
    browser.onItemsAdded = ^(NSInteger addedCount) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) {
            return;
        }
        [strongSelf.navigationController popToViewController:strongSelf animated:YES];
        [strongSelf reloadFromStore];
        NSString *message = addedCount == 1
            ? @"1 archivo añadido a la lista"
            : [NSString stringWithFormat:@"%ld archivos añadidos a la lista", (long)addedCount];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            [OTTheme showToast:message inView:strongSelf.view];
        });
    };
    [self.navigationController pushViewController:browser animated:YES];
}

- (void)openAddMusic
{
    OTAddMusicViewController *add = [[OTAddMusicViewController alloc] init];
    add.playlistId = self.playlistId;
    [self.navigationController pushViewController:add animated:YES];
}

#pragma mark - Menus

- (void)showHeaderMenu
{
    OTPlaylist *playlist = self.playlist;
    if (!playlist) {
        return;
    }
    __weak typeof(self) weakSelf = self;
    NSMutableArray<OTSheetAction *> *actions = [NSMutableArray array];
    [actions addObject:[OTSheetAction actionWithTitle:@"Reproducir todo" icon:OTIconPlay handler:^{
        [weakSelf playAll];
    }]];
    [actions addObject:[OTSheetAction actionWithTitle:@"Aleatorio" icon:OTIconShuffle handler:^{
        [weakSelf shuffleAll];
    }]];
    [actions addObject:[OTSheetAction actionWithTitle:@"Añadir desde el iPad" icon:OTIconFolder handler:^{
        [weakSelf openDiskBrowser];
    }]];
    [actions addObject:[OTSheetAction actionWithTitle:@"Añadir música de OpenTune" icon:OTIconMusicNote handler:^{
        [weakSelf openAddMusic];
    }]];
    [actions addObject:[OTSheetAction actionWithTitle:@"Renombrar lista" icon:OTIconEdit handler:^{
        [weakSelf promptRename];
    }]];
    NSUInteger pending = 0;
    for (OTItem *item in playlist.items) {
        if (!item.isLocalFile && ![[OTStore sharedStore] isDownloaded:item]) {
            pending++;
        }
    }
    if (pending > 0) {
        [actions addObject:[OTSheetAction actionWithTitle:@"Descargar pendientes" icon:OTIconDownload handler:^{
            [weakSelf downloadPendingItems];
        }]];
    }
    NSUInteger localWithoutArt = 0;
    for (OTItem *item in playlist.items) {
        if (item.isLocalFile && ![self hasArtworkForItem:item] &&
            [[NSFileManager defaultManager] fileExistsAtPath:item.localPath]) {
            localWithoutArt++;
        }
    }
    if (localWithoutArt > 0) {
        NSString *title = localWithoutArt == 1
            ? @"Buscar portada de la canción local"
            : [NSString stringWithFormat:@"Buscar portadas de %lu canciones locales", (unsigned long)localWithoutArt];
        [actions addObject:[OTSheetAction actionWithTitle:title icon:OTIconSearch handler:^{
            [weakSelf lookupLocalArtwork];
        }]];
    }
    OTSheetAction *deleteAction = [OTSheetAction actionWithTitle:@"Eliminar lista" icon:OTIconTrash handler:^{
        [weakSelf confirmDeletePlaylist];
    }];
    deleteAction.destructive = YES;
    [actions addObject:deleteAction];
    [actions addObject:[OTSheetAction actionWithTitle:@"Cancelar" icon:OTIconClose handler:nil]];
    OTSheetViewController *sheet = [OTSheetViewController sheetWithTitle:playlist.name
                                                                subtitle:@"Opciones de la lista"
                                                                 actions:actions];
    [sheet presentFrom:self];
}

- (void)promptRename
{
    __weak typeof(self) weakSelf = self;
    OTDialogViewController *dialog =
        [OTDialogViewController promptWithTitle:@"Renombrar lista"
                                        message:@"Escribe el nuevo nombre"
                                    placeholder:@"Mi lista"
                                          value:self.playlist.name
                                   confirmTitle:@"Guardar"
                                     completion:^(NSString *text) {
        NSString *name = [text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (name.length == 0) {
            name = @"Mi lista";
        }
        [[OTStore sharedStore] renamePlaylistWithId:weakSelf.playlistId name:name];
        [weakSelf reloadFromStore];
        [[NSNotificationCenter defaultCenter] postNotificationName:@"OTLibraryDidChangeNotification" object:nil];
    }];
    [dialog presentFrom:self];
}

- (void)confirmDeletePlaylist
{
    __weak typeof(self) weakSelf = self;
    OTDialogViewController *dialog =
        [OTDialogViewController dialogWithTitle:@"Eliminar lista"
                                         message:@"La lista se borrará. Los archivos de tu iPad y las descargas no se eliminan."
                                    confirmTitle:@"Eliminar"
                                     cancelTitle:@"Cancelar"
                                      completion:^(BOOL confirmed) {
        if (!confirmed) {
            return;
        }
        [[OTStore sharedStore] deletePlaylistWithId:weakSelf.playlistId];
        [[NSNotificationCenter defaultCenter] postNotificationName:@"OTLibraryDidChangeNotification" object:nil];
        [weakSelf.navigationController popViewControllerAnimated:YES];
    }];
    [dialog presentFrom:self];
}

- (void)downloadPendingItems
{
    OTPlaylist *playlist = self.playlist;
    NSInteger started = 0;
    for (OTItem *item in playlist.items) {
        if (!item.isLocalFile && item.isPlayable && ![[OTStore sharedStore] isDownloaded:item] &&
            ![[OTDownloads sharedDownloads] isDownloadingItem:item]) {
            [[OTDownloads sharedDownloads] downloadItem:item progress:nil completion:nil];
            started++;
        }
    }
    if (started > 0) {
        [OTTheme showToast:[NSString stringWithFormat:@"Descargando %ld canciones…", (long)started] inView:self.view];
        [self.tableView reloadData];
    } else {
        [OTTheme showToast:@"No hay canciones pendientes" inView:self.view];
    }
}

- (void)showMenuForItem:(OTItem *)item sourceView:(UIView *)sourceView
{
    if (!item) {
        return;
    }
    __weak typeof(self) weakSelf = self;
    NSMutableArray<OTSheetAction *> *actions = [NSMutableArray array];
    [actions addObject:[OTSheetAction actionWithTitle:@"Reproducir" icon:OTIconPlay handler:^{
        NSInteger originalIndex = [weakSelf originalIndexForItem:item];
        if (originalIndex != NSNotFound) {
            [weakSelf playPlaylistItemAtIndex:originalIndex];
        }
    }]];
    [actions addObject:[OTSheetAction actionWithTitle:@"Añadir a la cola" icon:OTIconQueue handler:^{
        [[OTPlayer sharedPlayer] addToQueue:item];
        [OTTheme showToast:@"Añadido a la cola" inView:weakSelf.view];
    }]];
    if (item.isLocalFile && ![self hasArtworkForItem:item] &&
        [[NSFileManager defaultManager] fileExistsAtPath:item.localPath]) {
        [actions addObject:[OTSheetAction actionWithTitle:@"Buscar portada" icon:OTIconSearch handler:^{
            [weakSelf lookupArtworkForLocalItem:item];
        }]];
    }
    if (!item.isLocalFile) {
        BOOL downloaded = [[OTStore sharedStore] isDownloaded:item];
        BOOL downloading = [[OTDownloads sharedDownloads] isDownloadingItem:item];
        if (downloaded) {
            OTSheetAction *removeDownload = [OTSheetAction actionWithTitle:@"Eliminar descarga" icon:OTIconTrash handler:^{
                [[OTStore sharedStore] removeDownloadForItem:item];
                [[NSNotificationCenter defaultCenter] postNotificationName:@"OTLibraryDidChangeNotification" object:nil];
                [weakSelf applyFiltersAndReload];
                [OTTheme showToast:@"Descarga eliminada" inView:weakSelf.view];
            }];
            removeDownload.destructive = YES;
            [actions addObject:removeDownload];
        } else if (downloading) {
            [actions addObject:[OTSheetAction actionWithTitle:@"Cancelar descarga" icon:OTIconClose handler:^{
                [[OTDownloads sharedDownloads] cancelItem:item];
                [weakSelf.tableView reloadData];
            }]];
        } else {
            [actions addObject:[OTSheetAction actionWithTitle:@"Descargar" icon:OTIconDownload handler:^{
                [weakSelf downloadSingleItem:item];
            }]];
        }
    }
    OTSheetAction *remove = [OTSheetAction actionWithTitle:@"Quitar de la lista" icon:OTIconTrash handler:^{
        [[OTStore sharedStore] removeItem:item fromPlaylistWithId:weakSelf.playlistId];
        [[NSNotificationCenter defaultCenter] postNotificationName:@"OTLibraryDidChangeNotification" object:nil];
        [weakSelf reloadFromStore];
        [OTTheme showToast:@"Quitado de la lista" inView:weakSelf.view];
    }];
    remove.destructive = YES;
    [actions addObject:remove];
    [actions addObject:[OTSheetAction actionWithTitle:@"Cancelar" icon:OTIconClose handler:nil]];
    OTSheetViewController *sheet = [OTSheetViewController sheetWithTitle:item.title
                                                                subtitle:[item displaySubtitle]
                                                                 actions:actions];
    [sheet presentFrom:self];
}

- (void)lookupLocalArtwork
{
    if (self.artworkLookupRunning) {
        [OTTheme showToast:@"Ya se están buscando portadas…" inView:self.view];
        return;
    }
    OTPlaylist *playlist = [[OTStore sharedStore] playlistWithId:self.playlistId];
    if (playlist && [self adoptExistingArtworkForPlaylist:playlist]) {
        [[OTStore sharedStore] savePlaylist:playlist];
        self.playlist = playlist;
    }
    NSMutableArray<OTItem *> *targets = [NSMutableArray array];
    NSUInteger localCount = 0;
    for (OTItem *item in playlist.items) {
        if (!item.isLocalFile) {
            continue;
        }
        localCount++;
        if (![self hasArtworkForItem:item] &&
            [[NSFileManager defaultManager] fileExistsAtPath:item.localPath]) {
            [targets addObject:item];
        }
    }
    if (localCount == 0) {
        [OTTheme showToast:@"Esta lista no tiene canciones locales" inView:self.view];
        return;
    }
    if (targets.count == 0) {
        [OTTheme showToast:@"Las canciones locales ya tienen portada" inView:self.view];
        return;
    }
    [self startArtworkLookupForTargets:targets];
}

- (void)lookupArtworkForLocalItem:(OTItem *)item
{
    if (!item.isLocalFile) {
        return;
    }
    [self startArtworkLookupForTargets:@[item]];
}

- (void)startArtworkLookupForTargets:(NSArray<OTItem *> *)targets
{
    if (self.artworkLookupRunning) {
        [OTTheme showToast:@"Ya se están buscando portadas…" inView:self.view];
        return;
    }
    NSMutableArray<OTItem *> *valid = [NSMutableArray array];
    for (OTItem *item in targets) {
        if (item.isLocalFile && ![self hasArtworkForItem:item] &&
            [[NSFileManager defaultManager] fileExistsAtPath:item.localPath]) {
            [valid addObject:item];
        }
    }
    if (valid.count == 0) {
        [OTTheme showToast:@"No hay canciones locales sin portada" inView:self.view];
        return;
    }
    self.artworkLookupRunning = YES;
    [self showArtworkProgress:0.0 animated:NO];
    [self processArtworkTargets:valid index:0 found:0];
}

- (void)showArtworkProgress:(CGFloat)progress animated:(BOOL)animated
{
    self.artworkProgressView.hidden = NO;
    [self.view bringSubviewToFront:self.artworkProgressView];
    [self.artworkProgressView setProgress:progress animated:animated];
}

#pragma mark - Seleccion multiple

- (void)handleLongPress:(UILongPressGestureRecognizer *)recognizer
{
    if (recognizer.state != UIGestureRecognizerStateBegan) {
        return;
    }
    CGPoint point = [recognizer locationInView:self.tableView];
    NSIndexPath *indexPath = [self.tableView indexPathForRowAtPoint:point];
    if (!indexPath) {
        return;
    }
    NSInteger originalIndex = [self originalIndexForFilteredRow:indexPath.row];
    if (originalIndex == NSNotFound) {
        return;
    }
    [self.headerView.searchField resignFirstResponder];
    if (!self.selectionMode) {
        self.selectionMode = YES;
        [self.selectedIndices removeAllIndexes];
        [self.selectedIndices addIndex:(NSUInteger)originalIndex];
        [self updateSelectionBar];
        [self.tableView reloadData];
    } else {
        if ([self.selectedIndices containsIndex:(NSUInteger)originalIndex]) {
            [self.selectedIndices removeIndex:(NSUInteger)originalIndex];
        } else {
            [self.selectedIndices addIndex:(NSUInteger)originalIndex];
        }
        [self updateSelectionBar];
        [self.tableView reloadData];
    }
}

- (void)exitSelectionMode
{
    if (!self.selectionMode) {
        return;
    }
    self.selectionMode = NO;
    [self.selectedIndices removeAllIndexes];
    [self updateSelectionBar];
    [self updateHeader];
    [self.tableView reloadData];
}

- (void)updateSelectionBar
{
    if (self.selectionMode) {
        NSUInteger count = self.selectedIndices.count;
        [self.backButton setImage:[OTTheme icon:OTIconClose size:22] forState:UIControlStateNormal];
        if (count == 0) {
            self.titleLabel.text = @"Selecciona canciones";
        } else if (count == 1) {
            self.titleLabel.text = @"1 seleccionada";
        } else {
            self.titleLabel.text = [NSString stringWithFormat:@"%lu seleccionadas", (unsigned long)count];
        }
        self.moreButton.hidden = YES;
        self.selectionActionButton.hidden = NO;
        self.selectionActionButton.enabled = (count > 0);
        self.selectionActionButton.alpha = count > 0 ? 1.0 : 0.5;
    } else {
        [self.backButton setImage:[OTTheme icon:OTIconBack size:22] forState:UIControlStateNormal];
        self.moreButton.hidden = NO;
        self.selectionActionButton.hidden = YES;
        self.selectionActionButton.enabled = YES;
        self.selectionActionButton.alpha = 1.0;
    }
}

- (NSArray<OTItem *> *)selectedItems
{
    NSMutableArray<OTItem *> *items = [NSMutableArray array];
    NSArray<OTItem *> *playlistItems = self.playlist.items ?: @[];
    NSUInteger total = playlistItems.count;
    [self.selectedIndices enumerateIndexesUsingBlock:^(NSUInteger idx, BOOL *stop) {
        if (idx < total) {
            [items addObject:playlistItems[idx]];
        }
    }];
    return items;
}

- (void)showSelectionActions
{
    if (!self.selectionMode) {
        return;
    }
    NSArray<OTItem *> *items = [self selectedItems];
    if (items.count == 0) {
        [OTTheme showToast:@"Selecciona al menos una canción" inView:self.view];
        return;
    }
    NSInteger playableCount = 0;
    NSInteger pendingCount = 0;
    NSInteger downloadedRemoteCount = 0;
    NSMutableArray<OTItem *> *localTargets = [NSMutableArray array];
    for (OTItem *item in items) {
        if (item.isPlayable) {
            playableCount++;
        }
        if (item.isLocalFile) {
            if (![self hasArtworkForItem:item] &&
                [[NSFileManager defaultManager] fileExistsAtPath:item.localPath]) {
                [localTargets addObject:item];
            }
        } else if ([[OTStore sharedStore] isDownloaded:item]) {
            downloadedRemoteCount++;
        } else {
            pendingCount++;
        }
    }

    __weak typeof(self) weakSelf = self;
    NSMutableArray<OTSheetAction *> *actions = [NSMutableArray array];

    if (playableCount > 0) {
        [actions addObject:[OTSheetAction actionWithTitle:@"Añadir a la cola"
                                                     subtitle:[NSString stringWithFormat:@"%ld %@", (long)playableCount,
                                                               playableCount == 1 ? @"canción" : @"canciones"]
                                                         icon:OTIconQueue
                                                      handler:^{
            NSInteger added = 0;
            for (OTItem *item in items) {
                if (item.isPlayable) {
                    [[OTPlayer sharedPlayer] addToQueue:item];
                    added++;
                }
            }
            [OTTheme showToast:[NSString stringWithFormat:@"%ld %@ a la cola", (long)added,
                                added == 1 ? @"añadida" : @"añadidas"] inView:weakSelf.view];
            [weakSelf exitSelectionMode];
        }]];
    }

    [actions addObject:[OTSheetAction actionWithTitle:@"Añadir a lista de reproducción"
                                                 icon:OTIconPlaylist
                                              handler:^{
        UIViewController *presenter = weakSelf;
        if (presenter) {
            OTPresentPlaylistPicker(presenter, items, ^(NSInteger added) {
                [weakSelf exitSelectionMode];
            });
        }
    }]];

    if (pendingCount > 0) {
        [actions addObject:[OTSheetAction actionWithTitle:@"Descargar seleccionadas"
                                                     icon:OTIconDownload
                                                  handler:^{
            NSInteger started = 0;
            for (OTItem *item in items) {
                if (!item.isLocalFile && item.isPlayable &&
                    ![[OTStore sharedStore] isDownloaded:item] &&
                    ![[OTDownloads sharedDownloads] isDownloadingItem:item]) {
                    [[OTDownloads sharedDownloads] downloadItem:item progress:nil completion:nil];
                    started++;
                }
            }
            if (started > 0) {
                [OTTheme showToast:[NSString stringWithFormat:@"Descargando %ld canciones…", (long)started]
                            inView:weakSelf.view];
            }
            [weakSelf exitSelectionMode];
            [weakSelf applyFiltersAndReload];
        }]];
    }

    if (localTargets.count > 0) {
        NSString *title = localTargets.count == 1
            ? @"Buscar portada de la canción local"
            : [NSString stringWithFormat:@"Buscar portadas de %lu canciones locales",
               (unsigned long)localTargets.count];
        [actions addObject:[OTSheetAction actionWithTitle:title
                                                     icon:OTIconSearch
                                                  handler:^{
            [weakSelf startArtworkLookupForTargets:localTargets];
            [weakSelf exitSelectionMode];
        }]];
    }

    if (downloadedRemoteCount > 0) {
        OTSheetAction *removeDownloads = [OTSheetAction actionWithTitle:@"Eliminar descarga"
                                                                  icon:OTIconTrash
                                                               handler:^{
            for (OTItem *item in items) {
                if (!item.isLocalFile && [[OTStore sharedStore] isDownloaded:item]) {
                    [[OTStore sharedStore] removeDownloadForItem:item];
                }
            }
            [[NSNotificationCenter defaultCenter] postNotificationName:@"OTLibraryDidChangeNotification" object:nil];
            [OTTheme showToast:@"Descargas eliminadas" inView:weakSelf.view];
            [weakSelf exitSelectionMode];
            [weakSelf applyFiltersAndReload];
        }];
        removeDownloads.destructive = YES;
        [actions addObject:removeDownloads];
    }

    OTSheetAction *remove = [OTSheetAction actionWithTitle:@"Quitar de la lista"
                                                     icon:OTIconTrash
                                                  handler:^{
        NSMutableIndexSet *indexes = [weakSelf.selectedIndices mutableCopy];
        NSInteger removed = [[OTStore sharedStore] removeItemsAtIndexes:indexes
                                                        fromPlaylistWithId:weakSelf.playlistId];
        [weakSelf exitSelectionMode];
        if (removed > 0) {
            [[NSNotificationCenter defaultCenter] postNotificationName:@"OTLibraryDidChangeNotification" object:nil];
            [weakSelf reloadFromStore];
            NSString *message = removed == 1
                ? @"Canción quitada de la lista"
                : [NSString stringWithFormat:@"%ld canciones quitadas de la lista", (long)removed];
            [OTTheme showToast:message inView:weakSelf.view];
        }
    }];
    remove.destructive = YES;
    [actions addObject:remove];

    [actions addObject:[OTSheetAction actionWithTitle:@"Cancelar" icon:OTIconClose handler:nil]];

    NSString *title = items.count == 1
        ? (items[0].title ?: @"1 canción")
        : [NSString stringWithFormat:@"%lu canciones seleccionadas", (unsigned long)items.count];
    OTSheetViewController *sheet = [OTSheetViewController sheetWithTitle:title
                                                                subtitle:@"Elige qué hacer"
                                                                 actions:actions];
    [sheet presentFrom:self];
}

- (void)processArtworkTargets:(NSArray<OTItem *> *)targets index:(NSInteger)index found:(NSInteger)found
{
    if (index >= (NSInteger)targets.count) {
        self.artworkLookupRunning = NO;
        [self showArtworkProgress:1.0 animated:YES];
        OTPlaylist *playlist = [[OTStore sharedStore] playlistWithId:self.playlistId];
        if (playlist) {
            self.playlist = playlist;
        }
        [self applyFiltersAndReload];
        NSString *message;
        if (found == 0) {
            message = @"No se encontraron portadas para las canciones locales";
        } else if (targets.count == 1) {
            message = @"Portada asignada";
        } else {
            message = [NSString stringWithFormat:@"Portadas encontradas: %ld de %lu",
                       (long)found, (unsigned long)targets.count];
        }
        [OTTheme showToast:message inView:self.view];
        __weak typeof(self) weakSelf = self;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.45 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            __strong typeof(weakSelf) strongSelf = weakSelf;
            if (strongSelf && !strongSelf.artworkLookupRunning) {
                strongSelf.artworkProgressView.hidden = YES;
            }
        });
        return;
    }
    OTItem *item = targets[index];
    __weak typeof(self) weakSelf = self;
    [OTArtworkLookup lookupArtworkForItem:item completion:^(NSString *artworkURLString,
                                                            NSString *matchedTitle,
                                                            NSString *matchedArtist,
                                                            NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            __strong typeof(weakSelf) strongSelf = weakSelf;
            if (!strongSelf) {
                return;
            }
            NSInteger newFound = found;
            if (artworkURLString.length > 0) {
                OTPlaylist *playlist = [[OTStore sharedStore] playlistWithId:strongSelf.playlistId];
                for (OTItem *stored in playlist.items) {
                    if (stored.isLocalFile &&
                        ((stored.itemId.length > 0 && [stored.itemId isEqualToString:item.itemId]) ||
                         (stored.localPath.length > 0 && [stored.localPath isEqualToString:item.localPath]))) {
                        stored.thumbnailURL = artworkURLString;
                        if (stored.title.length == 0 ||
                            [stored.title caseInsensitiveCompare:[[stored.localPath lastPathComponent] stringByDeletingPathExtension]] == NSOrderedSame) {
                            if (matchedTitle.length > 0) {
                                stored.title = matchedTitle;
                            }
                        }
                        if (([stored.artistsText length] == 0 ||
                             [stored.artistsText caseInsensitiveCompare:@"Archivo local"] == NSOrderedSame) &&
                            matchedArtist.length > 0) {
                            stored.artistsText = matchedArtist;
                            stored.subtitle = matchedArtist;
                        }
                        [[OTStore sharedStore] savePlaylist:playlist];
                        strongSelf.playlist = playlist;
                        break;
                    }
                }
                newFound++;
            }
            CGFloat done = (CGFloat)(index + 1) / (CGFloat)targets.count;
            [strongSelf showArtworkProgress:done animated:YES];
            [strongSelf processArtworkTargets:targets index:index + 1 found:newFound];
        });
    }];
}

- (void)downloadSingleItem:(OTItem *)item
{
    [OTTheme showToast:@"Descargando…" inView:self.view];
    __weak typeof(self) weakSelf = self;
    [[OTDownloads sharedDownloads] downloadItem:item progress:nil completion:^(BOOL success, NSError *error, NSString *path) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) {
            return;
        }
        if (success) {
            [OTTheme showToast:@"Descarga completada" inView:strongSelf.view];
        } else if (error.code != NSURLErrorCancelled) {
            [OTTheme showToast:(error.localizedDescription ?: @"No se pudo descargar") inView:strongSelf.view];
        }
        [strongSelf applyFiltersAndReload];
    }];
}

#pragma mark - Notificaciones y busqueda

- (void)searchChanged:(UITextField *)textField
{
    self.searchQuery = textField.text;
    [self applyFiltersAndReload];
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField
{
    [textField resignFirstResponder];
    return YES;
}

- (void)handleDownloadsChange:(NSNotification *)notification
{
    NSString *itemId = notification.userInfo[@"itemId"];
    NSNumber *progress = notification.userInfo[@"progress"];
    if (itemId.length > 0 && progress) {
        self.progressByItemId[itemId] = progress;
        for (NSIndexPath *indexPath in [self.tableView indexPathsForVisibleRows]) {
            if (indexPath.row >= (NSInteger)self.filteredItems.count) {
                continue;
            }
            OTItem *item = self.filteredItems[indexPath.row];
            if ([item.itemId isEqualToString:itemId]) {
                if ([[OTDownloads sharedDownloads] isDownloadingItem:item]) {
                    [self.tableView reloadRowsAtIndexPaths:@[indexPath] withRowAnimation:UITableViewRowAnimationNone];
                    OTPlaylistTrackCell *cell = (OTPlaylistTrackCell *)[self.tableView cellForRowAtIndexPath:indexPath];
                    if ([cell isKindOfClass:[OTPlaylistTrackCell class]]) {
                        [cell updateProgress:progress.doubleValue];
                    }
                }
            }
        }
        return;
    }
    if (itemId.length > 0) {
        [self.progressByItemId removeObjectForKey:itemId];
    }
    [self applyFiltersAndReload];
}

- (void)handlePlayerTrackChange
{
    if (self.isViewLoaded) {
        [self.tableView reloadData];
    }
}

- (void)handleBack
{
    if (self.selectionMode) {
        [self exitSelectionMode];
        return;
    }
    [self.navigationController popViewControllerAnimated:YES];
}

@end
