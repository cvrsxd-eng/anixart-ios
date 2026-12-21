#import "PlaybackChoices.h"
#import "PlayerViewController.h"
#import "PlaybackRules.hpp"
#import "AppDataController.h"
#import "AppColor.h"
#import "StringCvt.h"
#import <AVKit/AVKit.h>
#import <AVFoundation/AVFoundation.h>
#include <cmath>

static NSUserDefaults *Prefs() { return NSUserDefaults.standardUserDefaults; }
static NSString *const speedKey = @"player.speed";
static NSString *const capKey = @"player.quality";
static NSString *const nextKey = @"player.autoplay";
static NSString *const startOverKey = @"player.startOver";
static NSString *const stepKey = @"player.seek";
static NSString *const openingKey = @"player.opening";
static NSString *HistoryKey(anixart::ReleaseID rid) {
    auto uid = [[AppDataController sharedInstance] getMyProfileID];
    return [NSString stringWithFormat:@"watch.v2.%lld.%lld",static_cast<int64_t>(uid),static_cast<int64_t>(rid)];
}
static NSString *TimeKey(NSString *history, anixart::EpisodeSourceID source, int32_t position) {
    return [NSString stringWithFormat:@"%@.%lld.%d",history,static_cast<int64_t>(source),position];
}
static NSArray<NSNumber*> *Rates() { return @[@0.5,@0.75,@1,@1.25,@1.5,@1.75,@2]; }
static NSString *RateTitle(double rate) { return [NSString stringWithFormat:@"%g×",rate]; }
static NSString *QualityName(NSString *label) {
    int resolution = playback::resolution(label.UTF8String);
    if (resolution && [label isEqualToString:[@(resolution) stringValue]]) return [label stringByAppendingString:@"p"];
    return label.length ? label : @"Авто";
}

@implementation PlaybackSettingsController
-(instancetype)init { return [super initWithStyle:UITableViewStyleInsetGrouped]; }
-(void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Воспроизведение";
    self.tableView.backgroundColor = [AppColorProvider backgroundColor];
    self.tableView.rowHeight = 62;
}
-(NSInteger)numberOfSectionsInTableView:(UITableView*)table { return 2; }
-(NSInteger)tableView:(UITableView*)table numberOfRowsInSection:(NSInteger)section { return section ? 2 : 4; }
-(NSString*)tableView:(UITableView*)table titleForFooterInSection:(NSInteger)section {
    return section ? @"Позиция хранится на этом устройстве отдельно для каждого профиля, релиза, источника и серии." :
        @"Авто выбирает максимальное доступное качество. Пропуск опенинга перематывает на выбранное время от текущей позиции.";
}
-(UITableViewCell*)tableView:(UITableView*)table cellForRowAtIndexPath:(NSIndexPath*)index {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:nil];
    cell.backgroundColor = [AppColorProvider foregroundColor1];
    cell.textLabel.adjustsFontSizeToFitWidth = YES;
    cell.textLabel.minimumScaleFactor = .75;
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    if (index.section) {
        cell.textLabel.text = index.row ? @"Продолжать с места остановки" : @"Следующая серия автоматически";
        UISwitch *toggle = [UISwitch new];
        toggle.tag = index.row;
        toggle.on = index.row ? ![Prefs() boolForKey:startOverKey] : [Prefs() boolForKey:nextKey];
        [toggle addTarget:self action:@selector(toggle:) forControlEvents:UIControlEventValueChanged];
        cell.accessoryView = toggle;
    } else {
        cell.textLabel.text = @[@"Качество",@"Скорость",@"Двойное касание",@"Пропуск опенинга"][index.row];
        NSInteger cap = [Prefs() integerForKey:capKey];
        cell.detailTextLabel.text = @[
            cap > 0 ? [NSString stringWithFormat:@"%ldp",(long)cap] : @"Авто",
            RateTitle(playback::speed([Prefs() doubleForKey:speedKey])),
            [NSString stringWithFormat:@"%d с",playback::step((int)[Prefs() integerForKey:stepKey])],
            [NSString stringWithFormat:@"%d с",playback::opening((int)[Prefs() integerForKey:openingKey])]
        ][index.row];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    }
    return cell;
}
-(void)toggle:(UISwitch*)toggle {
    if (toggle.tag) [Prefs() setBool:!toggle.on forKey:startOverKey];
    else [Prefs() setBool:toggle.on forKey:nextKey];
}
-(void)tableView:(UITableView*)table didSelectRowAtIndexPath:(NSIndexPath*)index {
    [table deselectRowAtIndexPath:index animated:YES];
    if (index.section) return;
    NSArray *options = @[@[@0,@360,@480,@720,@1080,@1440,@2160], Rates(), @[@5,@10,@15,@30], @[@60,@75,@90,@120]][index.row];
    NSString *key = @[capKey,speedKey,stepKey,openingKey][index.row];
    UITableViewCell *cell = [table cellForRowAtIndexPath:index];
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:cell.textLabel.text message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    for (NSNumber *n in options) {
        NSString *name = index.row == 0 ? (n.intValue ? QualityName(n.stringValue) : @"Авто") :
            index.row == 1 ? RateTitle(n.doubleValue) : [NSString stringWithFormat:@"%@ с",n];
        [sheet addAction:[UIAlertAction actionWithTitle:name style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
            [Prefs() setObject:n forKey:key];
            [table reloadData];
        }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];
    sheet.popoverPresentationController.sourceView = cell;
    sheet.popoverPresentationController.sourceRect = cell.bounds;
    [self presentViewController:sheet animated:YES completion:nil];
}
@end

@interface AXEpisodePicker : UITableViewController <UISearchResultsUpdating>
@property(nonatomic, copy) NSArray<NSDictionary*> *entries;
@property(nonatomic, strong) NSMutableArray<NSNumber*> *indices;
@property(nonatomic) NSInteger selected;
@property(nonatomic, copy) void (^choose)(NSInteger);
@end
@implementation AXEpisodePicker
-(void)viewDidLoad {
    [super viewDidLoad];
    self.tableView.backgroundColor = [AppColorProvider backgroundColor];
    self.tableView.rowHeight = 60;
    self.tableView.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemClose target:self action:@selector(cancel)];
    UISearchController *search = [[UISearchController alloc] initWithSearchResultsController:nil];
    search.obscuresBackgroundDuringPresentation = NO;
    search.searchResultsUpdater = self;
    search.searchBar.placeholder = @"Найти серию";
    self.navigationItem.searchController = search;
    self.navigationItem.hidesSearchBarWhenScrolling = NO;
    self.definesPresentationContext = YES;
    [self updateSearchResultsForSearchController:search];
}
-(void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    if (self.selected < self.indices.count && !self.navigationItem.searchController.active)
        [self.tableView scrollToRowAtIndexPath:[NSIndexPath indexPathForRow:self.selected inSection:0] atScrollPosition:UITableViewScrollPositionMiddle animated:NO];
}
-(void)cancel { [self.navigationController.presentingViewController dismissViewControllerAnimated:YES completion:nil]; }
-(void)updateSearchResultsForSearchController:(UISearchController*)search {
    self.indices = [NSMutableArray array];
    NSString *query = search.searchBar.text;
    for (NSUInteger i=0;i<self.entries.count;++i)
        if (!query.length || [self.entries[i][@"name"] localizedCaseInsensitiveContainsString:query]) [self.indices addObject:@(i)];
    [self.tableView reloadData];
}
-(NSInteger)tableView:(UITableView*)table numberOfRowsInSection:(NSInteger)section { return self.indices.count; }
-(UITableViewCell*)tableView:(UITableView*)table cellForRowAtIndexPath:(NSIndexPath*)index {
    AXChoiceCell *cell = [AXChoiceCell cellForTable:table];
    NSInteger row = self.indices[index.row].integerValue;
    [cell configure:self.entries[row] active:self.selected == row];
    return cell;
}
-(void)tableView:(UITableView*)table didSelectRowAtIndexPath:(NSIndexPath*)index {
    NSInteger row = self.indices[index.row].integerValue;
    if (self.selected != row) self.choose(row);
    [self cancel];
}
@end

@interface PlayerViewController () <AVPictureInPictureControllerDelegate, UIGestureRecognizerDelegate> {
    anixart::ReleaseID _releaseID;
    anixart::EpisodeTypeID _typeID;
    anixart::EpisodeSourceID _sourceID;
    std::vector<anixart::Episode::Ptr> _episodes;
    NSInteger _index;
    NSUInteger _generation, _seekGeneration, _sourceRequest;
    double _sleepDeadline;
    BOOL _sleepAfterEpisode;
    BOOL _closing, _ready, _wantsPlay, _scrubbing, _seeking, _ended, _locked, _holding, _reported;
    BOOL _oldIdle, _interrupted, _failed;
    double _resumeAt, _lastSave, _hideAt, _started, _noticeUntil, _speed, _lastTick, _played;
    NSString *_name, *_voice, *_source, *_history, *_quality;
    NSDictionary<NSString*,NSURL*> *_streams;
    NSMutableSet<NSString*> *_tried;
    AVPlayer *_player;
    AVPlayerLayer *_video;
    AVPictureInPictureController *_pip;
    NSTimer *_timer;
    UIView *_chrome;
    CAGradientLayer *_shade;
    UILabel *_heading, *_subtitle, *_elapsed, *_duration, *_notice, *_status, *_separator, *_seekHint;
    UIView *_seekCircle;
    UIImageView *_seekArrows;
    UILabel *_previewTime;
    double _seekHintUntil;
    int _seekSum;
    UIButton *_close, *_prev, *_next, *_play, *_rate, *_qualityButton, *_list, *_fit, *_lock, *_skip, *_retry, *_pipButton, *_more;
    UISlider *_slider;
    UIProgressView *_buffer;
    double _panStart, _panTarget;
    BOOL _panActive;
    AVRoutePickerView *_route;
}
@end

@implementation PlayerViewController
+(NSDictionary*)lastSession:(anixart::ReleaseID)releaseID {
    NSString *history = HistoryKey(releaseID);
    NSDictionary *saved = [Prefs() dictionaryForKey:history];
    if (!saved || !saved[@"source"] || !saved[@"position"] || !saved[@"type"]) return nil;
    auto source = anixart::EpisodeSourceID([saved[@"source"] longLongValue]);
    double time = [Prefs() doubleForKey:TimeKey(history,source,[saved[@"position"] intValue])];
    return playback::resume(time,0) > 0 ? saved : nil;
}
+(double)progressForRelease:(anixart::ReleaseID)releaseID source:(anixart::EpisodeSourceID)sourceID position:(int32_t)position {
    return [Prefs() doubleForKey:TimeKey(HistoryKey(releaseID),sourceID,position)];
}
+(NSString*)timeString:(double)seconds {
    if (!playback::valid(seconds)) return @"--:--";
    int t = (int)seconds;
    if (t >= 3600) return [NSString stringWithFormat:@"%d:%02d:%02d",t/3600,t/60%60,t%60];
    return [NSString stringWithFormat:@"%02d:%02d",t/60,t%60];
}
-(instancetype)initWithRelease:(anixart::ReleaseID)releaseID type:(anixart::EpisodeTypeID)typeID
                        source:(anixart::EpisodeSourceID)sourceID title:(NSString*)title
                      typeName:(NSString*)typeName sourceName:(NSString*)sourceName
                      episodes:(const std::vector<anixart::Episode::Ptr>&)episodes index:(NSInteger)index {
    self = [super init];
    if (!self || index < 0 || index >= (NSInteger)episodes.size() || !episodes[index]) return nil;
    _releaseID = releaseID;
    _typeID = typeID;
    _sourceID = sourceID;
    _name = [title copy] ?: @"Anixart";
    _voice = [typeName copy] ?: @"";
    _source = [sourceName copy] ?: @"";
    _history = HistoryKey(releaseID);
    _episodes = episodes;
    _index = index;
    _speed = playback::speed([Prefs() doubleForKey:speedKey]);
    self.modalPresentationStyle = UIModalPresentationFullScreen;
    return self;
}
-(BOOL)prefersStatusBarHidden { return YES; }
-(BOOL)prefersHomeIndicatorAutoHidden { return _chrome.hidden; }
-(UIInterfaceOrientationMask)supportedInterfaceOrientations { return UIInterfaceOrientationMaskAllButUpsideDown; }
-(UIInterfaceOrientation)preferredInterfaceOrientationForPresentation { return UIInterfaceOrientationLandscapeRight; }
-(UIButton*)button:(NSString*)symbol label:(NSString*)label action:(SEL)action {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    b.tintColor = UIColor.whiteColor;
    [b setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];
    b.titleLabel.adjustsFontSizeToFitWidth = YES;
    b.titleLabel.minimumScaleFactor = .7;
    b.accessibilityLabel = label;
    if (symbol) [b setImage:[UIImage systemImageNamed:symbol] forState:UIControlStateNormal];
    else [b setTitle:label forState:UIControlStateNormal];
    [b addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    [_chrome addSubview:b];
    return b;
}
-(UILabel*)label:(CGFloat)size weight:(UIFontWeight)weight inView:(UIView*)parent {
    UILabel *label = [UILabel new];
    label.textColor = UIColor.whiteColor;
    label.font = [UIFont systemFontOfSize:size weight:weight];
    [parent addSubview:label];
    return label;
}
-(void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.blackColor;
    _player = [AVPlayer new];
    _player.allowsExternalPlayback = YES;
    _video = [AVPlayerLayer playerLayerWithPlayer:_player];
    _video.videoGravity = AVLayerVideoGravityResizeAspect;
    [self.view.layer addSublayer:_video];
    if ([AVPictureInPictureController isPictureInPictureSupported]) {
        _pip = [[AVPictureInPictureController alloc] initWithPlayerLayer:_video];
        _pip.delegate = self;
    }
    _chrome = [UIView new];
    [self.view addSubview:_chrome];
    _shade = [CAGradientLayer layer];
    _shade.colors = @[(id)[UIColor colorWithWhite:0 alpha:.85].CGColor,(id)[UIColor colorWithWhite:0 alpha:.12].CGColor,(id)[UIColor colorWithWhite:0 alpha:.8].CGColor];
    [_chrome.layer addSublayer:_shade];
    _heading = [self label:16 weight:UIFontWeightSemibold inView:_chrome];
    _subtitle = [self label:13 weight:UIFontWeightRegular inView:_chrome];
    _subtitle.textColor = [UIColor colorWithWhite:1 alpha:.77];
    _elapsed = [self label:12 weight:UIFontWeightMedium inView:_chrome];
    _duration = [self label:12 weight:UIFontWeightMedium inView:_chrome];
    _duration.textAlignment = NSTextAlignmentRight;
    _separator = [self label:13 weight:UIFontWeightMedium inView:_chrome];
    _separator.text = @"/";
    _separator.textAlignment = NSTextAlignmentCenter;
    _separator.textColor = [UIColor colorWithWhite:1 alpha:.55];
    _elapsed.font = _duration.font = [UIFont monospacedDigitSystemFontOfSize:12 weight:UIFontWeightMedium];
    _close = [self button:@"chevron.down" label:@"Закрыть" action:@selector(closePlayer)];
    _prev = [self button:@"backward.end.fill" label:@"Предыдущая серия" action:@selector(previousEpisode)];
    _play = [self button:@"play.fill" label:@"Воспроизвести" action:@selector(togglePlayback)];
    _next = [self button:@"forward.end.fill" label:@"Следующая серия" action:@selector(nextEpisode)];
    _rate = [self button:nil label:RateTitle(_speed) action:@selector(chooseSpeed)];
    _qualityButton = [self button:nil label:@"Авто" action:@selector(chooseQuality)];
    _list = [self button:@"list.bullet" label:@"Серии" action:@selector(chooseEpisode)];
    _fit = [self button:@"arrow.up.left.and.arrow.down.right" label:@"Заполнение экрана" action:@selector(changeFit)];
    _lock = [self button:@"lock.open" label:@"Заблокировать управление" action:@selector(toggleLock)];
    [_lock removeFromSuperview];
    [self.view addSubview:_lock];
    _skip = [self button:nil label:@"Пропустить опенинг" action:@selector(skipOpening)];
    _skip.layer.cornerRadius = 16;
    _skip.backgroundColor = [UIColor colorWithWhite:.16 alpha:.82];
    _skip.titleLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightMedium];
    _more = [self button:@"gearshape" label:@"Настройки" action:@selector(options)];
    _pipButton = [self button:@"pip.enter" label:@"Картинка в картинке" action:@selector(pictureInPicture)];
    _pipButton.hidden = !_pip;
    _route = [AVRoutePickerView new];
    _route.tintColor = UIColor.whiteColor;
    _route.activeTintColor = [UIColor colorWithRed:.96 green:.33 blue:.43 alpha:1];
    [_chrome addSubview:_route];
    _buffer = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
    _buffer.trackTintColor = UIColor.clearColor;
    _buffer.progressTintColor = [UIColor colorWithWhite:1 alpha:.55];
    _buffer.userInteractionEnabled = NO;
    [_chrome addSubview:_buffer];
    _slider = [UISlider new];
    _slider.minimumTrackTintColor = _route.activeTintColor;
    _slider.maximumTrackTintColor = [UIColor colorWithWhite:1 alpha:.42];
    [_slider addTarget:self action:@selector(beginScrub) forControlEvents:UIControlEventTouchDown];
    [_slider addTarget:self action:@selector(scrub) forControlEvents:UIControlEventValueChanged];
    [_slider addTarget:self action:@selector(endScrub) forControlEvents:UIControlEventTouchUpInside|UIControlEventTouchUpOutside|UIControlEventTouchCancel];
    [_chrome addSubview:_slider];
    _status = [self label:15 weight:UIFontWeightMedium inView:self.view];
    _status.textAlignment = NSTextAlignmentCenter;
    _status.numberOfLines = 2;
    _retry = [self button:nil label:@"Повторить" action:@selector(retry)];
    [_retry removeFromSuperview];
    [self.view addSubview:_retry];
    _retry.backgroundColor = [UIColor colorWithWhite:1 alpha:.2];
    _retry.layer.cornerRadius = 20;
    _notice = [self label:14 weight:UIFontWeightSemibold inView:self.view];
    _notice.backgroundColor = [UIColor colorWithWhite:0 alpha:.75];
    _notice.layer.cornerRadius = 18;
    _notice.clipsToBounds = YES;
    _notice.textAlignment = NSTextAlignmentCenter;
    _notice.hidden = YES;
    _seekCircle = [UIView new];
    _seekCircle.hidden = YES;
    _seekCircle.userInteractionEnabled = NO;
    _seekCircle.backgroundColor = [UIColor colorWithWhite:0 alpha:.48];
    _seekCircle.layer.cornerRadius = 70;
    [self.view addSubview:_seekCircle];
    _seekArrows = [[UIImageView alloc] initWithFrame:CGRectMake(46,32,48,48)];
    _seekArrows.contentMode = UIViewContentModeScaleAspectFit;
    _seekArrows.tintColor = UIColor.whiteColor;
    [_seekCircle addSubview:_seekArrows];
    _seekHint = [self label:16 weight:UIFontWeightSemibold inView:_seekCircle];
    _seekHint.frame = CGRectMake(0,82,140,24);
    _seekHint.textAlignment = NSTextAlignmentCenter;
    _previewTime = [self label:32 weight:UIFontWeightSemibold inView:self.view];
    _previewTime.textAlignment = NSTextAlignmentCenter;
    _previewTime.hidden = YES;
    _previewTime.layer.shadowOpacity = .85;
    _previewTime.layer.shadowRadius = 4;
    UITapGestureRecognizer *single = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(tapped)];
    UITapGestureRecognizer *doubleTap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(doubleTapped:)];
    doubleTap.numberOfTapsRequired = 2;
    [single requireGestureRecognizerToFail:doubleTap];
    UILongPressGestureRecognizer *hold = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(holdSpeed:)];
    hold.minimumPressDuration = .4;
    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(panTimeline:)];
    pan.maximumNumberOfTouches = 1;
    UIPinchGestureRecognizer *pinch = [[UIPinchGestureRecognizer alloc] initWithTarget:self action:@selector(pinchFit:)];
    for (UIGestureRecognizer *g in @[single,doubleTap,hold,pan,pinch]) {
        g.delegate = self;
        [self.view addGestureRecognizer:g];
    }
    NSNotificationCenter *nc = NSNotificationCenter.defaultCenter;
    [nc addObserver:self selector:@selector(ended:) name:AVPlayerItemDidPlayToEndTimeNotification object:nil];
    [nc addObserver:self selector:@selector(failedToEnd:) name:AVPlayerItemFailedToPlayToEndTimeNotification object:nil];
    [nc addObserver:self selector:@selector(background:) name:UIApplicationDidEnterBackgroundNotification object:nil];
    [nc addObserver:self selector:@selector(interruption:) name:AVAudioSessionInterruptionNotification object:nil];
    [nc addObserver:self selector:@selector(routeChanged:) name:AVAudioSessionRouteChangeNotification object:nil];
}

-(void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGRect bounds = self.view.bounds;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _video.frame = bounds;
    _chrome.frame = bounds;
    _shade.frame = bounds;
    [CATransaction commit];
    CGRect safe = self.view.safeAreaLayoutGuide.layoutFrame;
    CGFloat x = CGRectGetMinX(safe)+8, right = CGRectGetMaxX(safe)-8;
    CGFloat top = CGRectGetMinY(safe)+3, bottom = CGRectGetMaxY(safe)-4;
    CGFloat mid = CGRectGetMidX(safe), cy = CGRectGetMidY(safe)-10;
    CGFloat width = right-x;
    _close.frame = CGRectMake(x,top,44,48);
    _more.frame = CGRectMake(right-44,top,44,48);
    _route.frame = CGRectMake(right-88,top,44,48);
    _heading.frame = CGRectMake(x+46,top+3,MAX(1,width-136),23);
    _subtitle.frame = CGRectMake(x+46,top+26,MAX(1,width-136),19);
    _play.frame = CGRectMake(mid-32,cy-32,64,64);
    _play.layer.cornerRadius = 32;
    _play.backgroundColor = [UIColor colorWithWhite:0 alpha:.53];
    _play.imageView.preferredSymbolConfiguration = [UIImageSymbolConfiguration configurationWithPointSize:26 weight:UIImageSymbolWeightMedium];
    _prev.frame = CGRectMake(mid-116,cy-26,52,52);
    _next.frame = CGRectMake(mid+64,cy-26,52,52);
    _lock.frame = CGRectMake(x,bottom-44,44,44);
    _list.frame = CGRectMake(x+44,bottom-44,44,44);
    _fit.frame = CGRectMake(right-44,bottom-44,44,44);
    _pipButton.frame = CGRectMake(right-88,bottom-44,44,44);
    CGFloat edge = right-(_pip ? 88 : 44);
    _qualityButton.frame = CGRectMake(edge-62,bottom-44,62,44);
    _rate.frame = CGRectMake(edge-116,bottom-44,54,44);
    _elapsed.frame = CGRectMake(x+4,bottom-82,60,36);
    _duration.frame = CGRectMake(right-64,bottom-82,60,36);
    _slider.frame = CGRectMake(x+67,bottom-86,MAX(1,width-134),44);
    BOOL wide = width >= 520;
    [_rate setImage:wide ? [UIImage systemImageNamed:@"speedometer"] : nil forState:UIControlStateNormal];
    [_qualityButton setImage:wide ? [UIImage systemImageNamed:@"rectangle.on.rectangle"] : nil forState:UIControlStateNormal];
    _rate.imageEdgeInsets = _qualityButton.imageEdgeInsets = UIEdgeInsetsMake(0,-6,0,0);
    _separator.hidden = !wide;
    _duration.textAlignment = wide ? NSTextAlignmentLeft : NSTextAlignmentRight;
    _elapsed.textAlignment = wide ? NSTextAlignmentRight : NSTextAlignmentLeft;
    _elapsed.font = _duration.font = [UIFont monospacedDigitSystemFontOfSize:wide ? 13 : 12 weight:UIFontWeightMedium];
    if (wide) {
        _lock.frame = CGRectMake(right-44,top,44,50);
        _qualityButton.frame = CGRectMake(right-136,top,92,50);
        _rate.frame = CGRectMake(right-216,top,80,50);
        _heading.frame = CGRectMake(x+56,top+4,width-282,22);
        _subtitle.frame = CGRectMake(x+56,top+26,width-282,20);
        _play.frame = CGRectMake(mid-36,cy-36,72,72);
        _play.layer.cornerRadius = 36;
        _prev.frame = CGRectMake(mid-148,cy-24,48,48);
        _next.frame = CGRectMake(mid+100,cy-24,48,48);
        _slider.frame = CGRectMake(x+8,bottom-84,width-16,40);
        _elapsed.frame = CGRectMake(x,bottom-44,64,44);
        _separator.frame = CGRectMake(x+64,bottom-44,18,44);
        _duration.frame = CGRectMake(x+82,bottom-44,64,44);
        _fit.frame = CGRectMake(right-48,bottom-44,48,44);
        _pipButton.frame = CGRectMake(right-96,bottom-44,48,44);
        CGFloat trailing = right-(_pip ? 96 : 48);
        _list.frame = CGRectMake(trailing-48,bottom-44,48,44);
        _route.frame = CGRectMake(trailing-96,bottom-44,48,44);
        _more.frame = CGRectMake(trailing-144,bottom-44,48,44);
    }
    CGRect track = [_slider trackRectForBounds:_slider.bounds];
    _buffer.frame = CGRectMake(_slider.frame.origin.x+track.origin.x,CGRectGetMidY(_slider.frame)-1,track.size.width,2);
    _skip.frame = CGRectMake(right-168,bottom-125,160,34);
    if (wide && CGRectIntersectsRect(_skip.frame,_next.frame))
        _skip.frame = CGRectMake(right-168,top+53,160,34);
    _status.frame = CGRectMake(x,top+51,width,46);
    _status.userInteractionEnabled = NO;
    _retry.frame = CGRectMake(mid-70,cy+48,140,40);
    _previewTime.frame = CGRectMake(mid-116,MAX(top+48,cy-100),232,44);
    _notice.frame = CGRectMake(mid-MIN(145,width/2),top+53,MIN(width,290),36);
    [self updateSkip];
}
-(void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    if (_timer || _closing) return;
    _oldIdle = UIApplication.sharedApplication.idleTimerDisabled;
    __weak PlayerViewController *weakSelf = self;
    _timer = [NSTimer timerWithTimeInterval:.3 repeats:YES block:^(NSTimer *timer) {
        [weakSelf tick];
    }];
    [NSRunLoop.mainRunLoop addTimer:_timer forMode:NSRunLoopCommonModes];
    [self loadEpisode:_index];
}
-(void)viewDidDisappear:(BOOL)animated {
    [super viewDidDisappear:animated];
    if (self.isBeingDismissed || !self.presentingViewController) [self stopPlayback];
}
-(void)dealloc {
    [_timer invalidate];
    [NSNotificationCenter.defaultCenter removeObserver:self];
    [_player pause];
}
-(void)stopPlayback {
    if (_closing) return;
    [self saveProgress];
    _closing = YES;
    ++_generation;
    ++_seekGeneration;
    [_timer invalidate];
    _timer = nil;
    [NSNotificationCenter.defaultCenter removeObserver:self];
    [_pip stopPictureInPicture];
    _pip.delegate = nil;
    [_player pause];
    [_player replaceCurrentItemWithPlayerItem:nil];
    UIApplication.sharedApplication.idleTimerDisabled = _oldIdle;
}
-(void)closePlayer {
    [self stopPlayback];
    [self dismissViewControllerAnimated:YES completion:nil];
}
-(NSString*)episodeTitle:(NSInteger)index {
    auto ep = _episodes[index];
    NSString *name = TO_NSSTRING(ep->name);
    return name.length ? name : [NSString stringWithFormat:@"Серия %ld",(long)index+1];
}
-(double)currentTime { return _player.currentItem ? CMTimeGetSeconds(_player.currentTime) : 0; }
-(double)length { return _player.currentItem ? CMTimeGetSeconds(_player.currentItem.duration) : 0; }
-(NSString*)timeKey { return TimeKey(_history,_sourceID,_episodes[_index]->position); }
-(void)saveProgress {
    if (!_ready || _ended || _closing || _seeking || _failed || _played < 1) return;
    double current = [self currentTime];
    if (!playback::valid(current)) return;
    if (!playback::resume(current,[self length])) {
        [Prefs() removeObjectForKey:self.timeKey];
        return;
    }
    [Prefs() setDouble:current forKey:self.timeKey];
    [Prefs() setObject:@{@"source":@(static_cast<int64_t>(_sourceID)),@"type":@(static_cast<int64_t>(_typeID)),
                         @"position":@(_episodes[_index]->position),@"voice":_voice,@"server":_source,
                         @"episode":[self episodeTitle:_index]} forKey:_history];
    _lastSave = CACurrentMediaTime();
}
-(void)markWatched {
    auto episode = _episodes[_index];
    if (_reported || episode->is_watched || ![HistoryKey(_releaseID) isEqualToString:_history]) return;
    _reported = YES;
    auto rid = _releaseID;
    auto source = _sourceID;
    [[LibanixartApi sharedInstance] asyncCall:^BOOL(anixart::Api *api) {
        api->episodes().add_watched_episode(rid,source,episode->position);
        return NO;
    } completion:^(BOOL failed) {
        if (!failed) episode->is_watched = true;
    }];
}
-(void)loading:(NSString*)message {
    _failed = NO;
    _ready = NO;
    _ended = NO;
    _holding = _scrubbing = _seeking = _panActive = NO;
    _seekCircle.hidden = YES;
    _previewTime.hidden = YES;
    _seekHintUntil = 0;
    _buffer.progress = 0;
    ++_seekGeneration;
    _started = CACurrentMediaTime();
    [_player pause];
    [_player replaceCurrentItemWithPlayerItem:nil];
    _status.hidden = NO;
    _status.text = message;
    _retry.hidden = YES;
    _play.hidden = YES;
    _slider.enabled = NO;
    _skip.hidden = YES;
    _notice.hidden = YES;
    _elapsed.text = [PlayerViewController timeString:_resumeAt];
    _duration.text = @"--:--";
    _slider.value = 0;
    [self showControls:YES];
}
-(void)loadEpisode:(NSInteger)index {
    if (_closing || index < 0 || index >= (NSInteger)_episodes.size()) return;
    [self saveProgress];
    _index = index;
    _reported = NO;
    if (_locked) [self toggleLock];
    _played = 0;
    _wantsPlay = YES;
    _resumeAt = [Prefs() boolForKey:startOverKey] ? 0 : [Prefs() doubleForKey:self.timeKey];
    _streams = nil;
    _quality = nil;
    _tried = [NSMutableSet set];
    _heading.text = _name;
    _subtitle.text = [NSString stringWithFormat:@"%@%@  ·  %@  ·  %@",_episodes[index]->is_filler ? @"Филлер · " : @"",[self episodeTitle:_index],_voice,_source];
    _prev.enabled = index > 0;
    _next.enabled = playback::hasNext(index,_episodes.size());
    _qualityButton.enabled = NO;
    [_qualityButton setTitle:@"Авто" forState:UIControlStateNormal];
    [self loading:@"Получаем ссылки на видео…"];
    NSUInteger token = ++_generation;
    auto rid = _releaseID;
    auto source = _sourceID;
    int32_t position = _episodes[index]->position;
    NSMutableDictionary<NSString*,NSURL*> *streams = [NSMutableDictionary dictionary];
    LibanixartApi *proxy = [LibanixartApi sharedInstance];
    __weak PlayerViewController *weakSelf = self;
    [proxy asyncCall:^BOOL(anixart::Api *api) {
        try {
            auto target = api->episodes().get_episode_target(rid,source,position);
            if (!target || target->url.empty()) return YES;
            NSString *targetString = TO_NSSTRING(target->url);
            NSURL *direct = [NSURL URLWithString:targetString ?: @""];
            if (direct.host.length && [direct.scheme.lowercaseString isEqualToString:@"https"] &&
                [@[@"m3u8",@"mp4",@"mov",@"m4v"] containsObject:direct.pathExtension.lowercaseString]) {
                streams[@"Авто"] = direct;
            } else {
                // The shared parser has mutable state. Serialize parsing across rapid episode switches.
                @synchronized (proxy) {
                    auto found = proxy.parsers->extract_info(target->url);
                    for (const auto& entry : found) {
                        NSString *label = [NSString stringWithUTF8String:entry.first.c_str()];
                        NSString *raw = [NSString stringWithUTF8String:entry.second.c_str()];
                        if (!raw.length) continue;
                        if ([raw hasPrefix:@"//"]) raw = [@"https:" stringByAppendingString:raw];
                        NSURL *url = [NSURL URLWithString:raw];
                        if (!url.host.length || ![url.scheme.lowercaseString isEqualToString:@"https"]) continue;
                        streams[label.length ? label : @"Авто"] = url;
                    }
                }
            }
        } catch (const std::exception&) {
            return YES;
        }
        return streams.count == 0;
    } completion:^(BOOL failed) {
        PlayerViewController *owner = weakSelf;
        if (!owner || owner->_closing || token != owner->_generation) return;
        if (failed || streams.count == 0) {
            [owner showError:@"Не удалось получить видео. Попробуй другой источник или повтори загрузку."];
            return;
        }
        owner->_streams = [streams copy];
        [owner openQuality:[owner bestQuality] at:owner->_resumeAt];
    }];
}
-(NSString*)bestQuality {
    int cap = (int)[Prefs() integerForKey:capKey];
    NSString *best = nil;
    int high = -1;
    for (NSString *key in [_streams.allKeys sortedArrayUsingSelector:@selector(compare:)]) {
        if ([_tried containsObject:key]) continue;
        int score = playback::rank(playback::resolution(key.UTF8String),cap);
        if (score > high) { high = score; best = key; }
    }
    return best;
}
-(void)openQuality:(NSString*)label at:(double)position {
    if (!label || !_streams[label]) { [self showError:@"Нет доступных вариантов видео"]; return; }
    ++_generation;
    _resumeAt = playback::valid(position) ? position : 0;
    _quality = label;
    [_tried addObject:label];
    [self loading:@"Загружаем видео…"];
    [_qualityButton setTitle:QualityName(label) forState:UIControlStateNormal];
    _qualityButton.enabled = _streams.count > 1;
    AVPlayerItem *item = [AVPlayerItem playerItemWithURL:_streams[label]];
    NSInteger cap = [Prefs() integerForKey:capKey];
    if (cap > 0 && [_streams[label].pathExtension.lowercaseString isEqual:@"m3u8"])
        item.preferredMaximumResolution = CGSizeMake(ceil(cap*16.0/9.0),cap);
    AVMutableMetadataItem *title = [AVMutableMetadataItem new];
    title.identifier = AVMetadataCommonIdentifierTitle;
    title.value = [NSString stringWithFormat:@"%@ · %@",_name,[self episodeTitle:_index]];
    title.extendedLanguageTag = @"und";
    item.externalMetadata = @[title];
    [_player replaceCurrentItemWithPlayerItem:item];
}
-(void)showError:(NSString*)message {
    if (_closing || _failed) return;
    ++_generation;
    ++_seekGeneration;
    [self saveProgress];
    _failed = YES;
    _ready = NO;
    _locked = NO;
    [_lock setImage:[UIImage systemImageNamed:@"lock.open"] forState:UIControlStateNormal];
    [_player pause];
    _status.hidden = NO;
    _status.text = message;
    _retry.hidden = NO;
    _play.hidden = YES;
    _slider.enabled = NO;
    _skip.hidden = YES;
    [self showControls:YES];
}
-(void)streamFailed {
    if (_failed || _closing) return;
    double current = [self currentTime];
    double position = playback::switchPosition(current,_resumeAt,_ready,_seeking);
    _resumeAt = position;
    [self saveProgress];
    NSString *alternative = [self bestQuality];
    if (alternative && _tried.count < 3) {
        [self openQuality:alternative at:position];
    } else {
        [self showError:@"Видео недоступно. Проверь соединение или выбери другой источник."];
    }
}
-(void)retry {
    double position = playback::switchPosition([self currentTime],_resumeAt,_ready,_seeking);
    BOOL paused = _ready && !_wantsPlay;
    [self loadEpisode:_index];
    if (paused) _wantsPlay = NO;
    if (playback::valid(position) && position > 0) _resumeAt = position;
}
-(void)previousEpisode { [self loadEpisode:_index-1]; }
-(void)nextEpisode { [self loadEpisode:_index+1]; }

-(void)showControls:(BOOL)visible {
    _chrome.hidden = !visible || _locked;
    _lock.hidden = !visible;
    _hideAt = CACurrentMediaTime()+4;
    [self setNeedsUpdateOfHomeIndicatorAutoHidden];
}
-(void)showNotice:(NSString*)message {
    _notice.text = message;
    _notice.hidden = NO;
    _noticeUntil = CACurrentMediaTime()+1.3;
}
-(void)updateSkip {
    double t = [self currentTime], d = [self length];
    int amount = playback::opening((int)[Prefs() integerForKey:openingKey]);
    _skip.hidden = !_ready || _ended || _failed || t > 300 || !playback::valid(d) || d-t <= amount+5;
    if (CGRectIntersectsRect(_skip.frame,_next.frame) || CGRectIntersectsRect(_skip.frame,_play.frame)) _skip.hidden = YES;
}
-(void)tick {
    if (_closing) return;
    double now = CACurrentMediaTime();
    if (playback::expired(_sleepDeadline,now)) {
        _sleepDeadline = 0;
        _wantsPlay = NO;
        [_player pause];
        [self saveProgress];
        if (_locked) [self toggleLock];
        [self showControls:YES];
        [self showNotice:@"Таймер сна · пауза"];
    }
    double delta = now-_lastTick;
    _lastTick = now;
    if (now >= _seekHintUntil) _seekCircle.hidden = YES;
    if (now > _noticeUntil && !_holding) _notice.hidden = YES;
    UIApplication.sharedApplication.idleTimerDisabled = _oldIdle || (!_failed && _wantsPlay && !_ended);
    if (_failed) return;
    AVPlayerItem *item = _player.currentItem;
    if (item && item.status == AVPlayerItemStatusFailed) { [self streamFailed]; return; }
    if (!_ready) {
        if (item && item.status == AVPlayerItemStatusReadyToPlay) {
            _ready = YES;
            _status.text = nil;
            _status.hidden = YES;
            _play.hidden = NO;
            double saved = playback::resume(_resumeAt,[self length]);
            if (saved > 0) {
                [self seek:saved];
                [self showNotice:[NSString stringWithFormat:@"Продолжаем с %@",[PlayerViewController timeString:saved]]];
            } else if (_wantsPlay) {
                [self playAtSpeed];
            }
            [self showControls:YES];
        } else if (now-_started > 35) {
            if (item) [self streamFailed];
            else [self showError:@"Источник не ответил вовремя. Повтори загрузку или смени источник."];
        }
        return;
    }
    BOOL playing = _player.timeControlStatus == AVPlayerTimeControlStatusPlaying;
    BOOL waiting = _player.timeControlStatus == AVPlayerTimeControlStatusWaitingToPlayAtSpecifiedRate;
    if (playing && !_scrubbing && !_seeking) {
        if (delta > 0 && delta < 1.5) _played += delta;
        if (_played >= 5) [self markWatched];
        if (now-_lastSave >= 5) [self saveProgress];
    }
    if (_seeking && now-_started > 30) { [self streamFailed]; return; }
    if (!_seeking && (playing || !_wantsPlay || _scrubbing || _interrupted)) _started = now;
    if (waiting && _wantsPlay && now-_started > 30) { [self streamFailed]; return; }
    BOOL buffering = waiting && _wantsPlay && !_scrubbing && now-_started > .8;
    _play.hidden = NO;
    if (buffering && now >= _noticeUntil) [self showNotice:@"Буферизация…"];
    if (!buffering && [_notice.text isEqualToString:@"Буферизация…"]) {
        _notice.hidden = YES;
        _noticeUntil = 0;
    }
    BOOL active = playing || (waiting && _wantsPlay);
    [_play setImage:[UIImage systemImageNamed:_ended ? @"arrow.counterclockwise" : active ? @"pause.fill" : @"play.fill"] forState:UIControlStateNormal];
    _play.accessibilityLabel = _ended ? @"Сначала" : active ? @"Пауза" : @"Воспроизвести";
    _pipButton.enabled = _pip.isPictureInPicturePossible || _pip.isPictureInPictureActive;
    double time = [self currentTime], duration = [self length];
    _slider.enabled = playback::valid(duration) && duration > 0;
    double buffered = 0;
    if (_slider.enabled) {
        for (NSValue *value in item.loadedTimeRanges) {
            CMTimeRange range = value.CMTimeRangeValue;
            double start = CMTimeGetSeconds(range.start);
            double end = start + CMTimeGetSeconds(range.duration);
            if (start <= time+.25 && end >= time && playback::valid(end)) buffered = MAX(buffered,end/duration);
        }
    }
    _buffer.progress = MIN(1,buffered);
    if (!_scrubbing && !_seeking) {
        _elapsed.text = [PlayerViewController timeString:time];
        _duration.text = [PlayerViewController timeString:duration];
        _slider.value = _slider.enabled && playback::valid(time) ? time / duration : 0;
    }
    [self updateSkip];
    if (playing && !_scrubbing && !self.presentedViewController && now >= _hideAt && !_lock.hidden && !UIAccessibilityIsVoiceOverRunning())
        [self showControls:NO];
}
-(void)playAtSpeed {
    if (!_ready || _closing || _failed || _interrupted) return;
    _wantsPlay = YES;
    _started = CACurrentMediaTime();
    [_player playImmediatelyAtRate:_holding ? 2 : (float)_speed];
}
-(void)togglePlayback {
    if (!_ready) return;
    if (_ended) {
        _wantsPlay = YES;
        [self seek:0];
    } else if (_player.rate != 0 || _player.timeControlStatus == AVPlayerTimeControlStatusWaitingToPlayAtSpecifiedRate) {
        _wantsPlay = NO;
        [_player pause];
        [self saveProgress];
    } else {
        [self playAtSpeed];
    }
    [self showControls:YES];
}
-(void)seek:(double)seconds {
    if (!_ready || _closing) return;
    double target = playback::clamp(seconds,[self length]);
    _ended = NO;
    _seeking = YES;
    _resumeAt = target;
    _started = CACurrentMediaTime();
    NSUInteger token = ++_seekGeneration;
    _elapsed.text = [PlayerViewController timeString:target];
    __weak PlayerViewController *weakSelf = self;
    [_player seekToTime:CMTimeMakeWithSeconds(target,600) toleranceBefore:CMTimeMake(1,4) toleranceAfter:CMTimeMake(1,4) completionHandler:^(BOOL finished) {
        dispatch_async(dispatch_get_main_queue(), ^{
            PlayerViewController *owner = weakSelf;
            if (!owner || owner->_closing || token != owner->_seekGeneration) return;
            owner->_seeking = NO;
            if (owner->_wantsPlay && !owner->_scrubbing) [owner playAtSpeed];
            if (finished) [owner saveProgress];
        });
    }];
}
-(BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer*)gesture {
    if (![gesture isKindOfClass:UIPanGestureRecognizer.class]) return YES;
    CGPoint velocity = [(UIPanGestureRecognizer*)gesture velocityInView:self.view];
    return _ready && !_locked && !_scrubbing && !_seeking && _slider.enabled && fabs(velocity.x) > fabs(velocity.y);
}
-(void)panTimeline:(UIPanGestureRecognizer*)pan {
    if (pan.state == UIGestureRecognizerStateBegan) {
        _panStart = _panTarget = [self currentTime];
        if (!playback::valid(_panStart)) return;
        _panActive = YES;
        [self beginScrub];
        [self showControls:YES];
    }
    if (!_panActive) return;
    if (pan.state == UIGestureRecognizerStateChanged) {
        double duration = [self length];
        if (!playback::valid(duration) || duration <= 0) return;
        double fraction = [pan translationInView:self.view].x / MAX(1,self.view.bounds.size.width);
        _panTarget = playback::scrubTarget(_panStart,fraction,duration);
        _slider.value = _panTarget / duration;
        _elapsed.text = [PlayerViewController timeString:_panTarget];
        _previewTime.text = _elapsed.text;
        _previewTime.hidden = NO;
    } else if (pan.state == UIGestureRecognizerStateEnded || pan.state == UIGestureRecognizerStateCancelled || pan.state == UIGestureRecognizerStateFailed) {
        _previewTime.hidden = YES;
        _panActive = _scrubbing = NO;
        if (pan.state == UIGestureRecognizerStateEnded) [self seek:_panTarget];
        else if (_wantsPlay) [self playAtSpeed];
        [self showControls:YES];
    }
}
-(void)beginScrub {
    _scrubbing = YES;
    [_player pause];
}
-(void)scrub {
    _elapsed.text = [PlayerViewController timeString:_slider.value * [self length]];
    _hideAt = CACurrentMediaTime()+4;
    _previewTime.text = _elapsed.text;
    _previewTime.hidden = !_scrubbing;
    if (!_scrubbing) [self seek:_slider.value * [self length]];
}
-(void)endScrub {
    _previewTime.hidden = YES;
    _scrubbing = NO;
    [self seek:_slider.value * [self length]];
    [self showControls:YES];
}
-(void)skipOpening {
    int amount = playback::opening((int)[Prefs() integerForKey:openingKey]);
    [self seek:[self currentTime]+amount];
    [self showNotice:[NSString stringWithFormat:@"+%d с",amount]];
}
-(BOOL)gestureRecognizer:(UIGestureRecognizer*)gesture shouldReceiveTouch:(UITouch*)touch {
    for (UIView *v = touch.view; v; v = v.superview)
        if ([v isKindOfClass:UIControl.class] || v == _route) return NO;
    return YES;
}
-(void)tapped {
    if (_failed || !_ready) return;
    [self showControls:_lock.hidden];
}
-(void)doubleTapped:(UITapGestureRecognizer*)tap {
    if (_locked || !_ready || !_slider.enabled) return;
    CGFloat fraction = [tap locationInView:self.view].x / MAX(1,self.view.bounds.size.width);
    int jump = playback::jump(fraction,(int)[Prefs() integerForKey:stepKey]);
    double now = CACurrentMediaTime();
    if (now >= _seekHintUntil || (_seekSum < 0) != (jump < 0)) _seekSum = 0;
    double start = _seeking ? _resumeAt : [self currentTime];
    double target = playback::clamp(start+jump,[self length]);
    if (!playback::valid(start)) return;
    _seekSum += (int)round(target-start);
    [self seek:target];
    _seekHintUntil = now + .85;
    CGRect safe = self.view.safeAreaLayoutGuide.layoutFrame;
    CGFloat center = CGRectGetMinX(safe)+CGRectGetWidth(safe)*(jump < 0 ? .21 : .79);
    center = MAX(CGRectGetMinX(safe)+70, MIN(center,CGRectGetMaxX(safe)-70));
    _seekCircle.frame = CGRectMake(center-70,CGRectGetMidY(safe)-70,140,140);
    _seekArrows.image = [UIImage systemImageNamed:jump < 0 ? @"backward.fill" : @"forward.fill"];
    _seekHint.text = [NSString stringWithFormat:@"%d сек.",abs(_seekSum)];
    _seekCircle.hidden = NO;
    [_seekCircle.layer removeAllAnimations];
    _seekCircle.alpha = 1;
    [UIView animateWithDuration:.22 delay:.63 options:UIViewAnimationOptionBeginFromCurrentState animations:^{
        self->_seekCircle.alpha = 0;
    } completion:nil];
}
-(void)holdSpeed:(UILongPressGestureRecognizer*)gesture {
    if (gesture.state == UIGestureRecognizerStateBegan && !_locked && _player.rate > 0) {
        _holding = YES;
        _player.rate = 2;
        [self showNotice:@"Ускорение  2×"];
    } else if (_holding && gesture.state != UIGestureRecognizerStateChanged) {
        _holding = NO;
        if (_player.rate > 0) _player.rate = (float)_speed;
        _notice.hidden = YES;
    }
}
-(void)toggleLock {
    if (!_ready) return;
    _locked = !_locked;
    [_lock setImage:[UIImage systemImageNamed:_locked ? @"lock.fill" : @"lock.open"] forState:UIControlStateNormal];
    _lock.accessibilityLabel = _locked ? @"Разблокировать" : @"Заблокировать управление";
    [self showControls:YES];
    if (_locked) [self showNotice:@"Управление заблокировано"];
}
-(void)pinchFit:(UIPinchGestureRecognizer*)pinch {
    if (_locked || !_ready || pinch.state != UIGestureRecognizerStateEnded) return;
    BOOL fit = [_video.videoGravity isEqualToString:AVLayerVideoGravityResizeAspect];
    if ((fit && pinch.scale > 1.12) || (!fit && pinch.scale < .88)) [self changeFit];
}
-(void)changeFit {
    BOOL fit = [_video.videoGravity isEqualToString:AVLayerVideoGravityResizeAspect];
    _video.videoGravity = fit ? AVLayerVideoGravityResizeAspectFill : AVLayerVideoGravityResizeAspect;
    [self showNotice:fit ? @"Заполнить экран" : @"По размеру экрана"];
}
-(void)ended:(NSNotification*)note {
    if (_closing || _ended || note.object != _player.currentItem) return;
    _ended = YES;
    _wantsPlay = NO;
    if (_played >= 5) [self markWatched];
    [Prefs() removeObjectForKey:self.timeKey];
    NSDictionary *last = [Prefs() dictionaryForKey:_history];
    if ([last[@"position"] intValue] == _episodes[_index]->position &&
        [last[@"source"] longLongValue] == static_cast<int64_t>(_sourceID))
        [Prefs() removeObjectForKey:_history];
    BOOL stopHere = playback::stopAtEnd(_sleepAfterEpisode,_sleepDeadline,CACurrentMediaTime());
    _sleepAfterEpisode = NO;
    if (stopHere) _sleepDeadline = 0;
    if (!stopHere && [Prefs() boolForKey:nextKey] && playback::hasNext(_index,_episodes.size())) [self nextEpisode];
    else {
        if (_locked) [self toggleLock];
        [self showControls:YES];
    }
}
-(void)failedToEnd:(NSNotification*)note {
    if (note.object == _player.currentItem) [self streamFailed];
}
-(void)background:(NSNotification*)note {
    [self saveProgress];
    if (!_pip.isPictureInPictureActive && !_player.externalPlaybackActive) {
        _wantsPlay = NO;
        [_player pause];
    }
}
-(void)interruption:(NSNotification*)note {
    if ([note.userInfo[AVAudioSessionInterruptionTypeKey] unsignedIntegerValue] == AVAudioSessionInterruptionTypeBegan) {
        _interrupted = YES;
        [self saveProgress];
        [_player pause];
    } else {
        _interrupted = NO;
        if (_wantsPlay && ([note.userInfo[AVAudioSessionInterruptionOptionKey] unsignedIntegerValue] & AVAudioSessionInterruptionOptionShouldResume)) [self playAtSpeed];
        else _wantsPlay = NO;
    }
}
-(void)routeChanged:(NSNotification*)note {
    if ([note.userInfo[AVAudioSessionRouteChangeReasonKey] unsignedIntegerValue] != AVAudioSessionRouteChangeReasonOldDeviceUnavailable) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        self->_wantsPlay = NO;
        [self->_player pause];
        [self saveProgress];
        [self showControls:YES];
    });
}
-(void)pictureInPicture {
    if (_pip.isPictureInPictureActive) [_pip stopPictureInPicture];
    else if (_pip.isPictureInPicturePossible) [_pip startPictureInPicture];
}
-(void)pictureInPictureController:(AVPictureInPictureController*)controller restoreUserInterfaceForPictureInPictureStopWithCompletionHandler:(void (^)(BOOL))completion {
    completion(!_closing && self.view.window != nil);
}

-(void)presentMenu:(UIAlertController*)menu from:(UIView*)button {
    [menu addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];
    menu.popoverPresentationController.sourceView = button;
    menu.popoverPresentationController.sourceRect = button.bounds;
    [self showControls:YES];
    [self presentViewController:menu animated:YES completion:nil];
}
-(void)chooseSpeed {
    UIAlertController *menu = [UIAlertController alertControllerWithTitle:@"Скорость" message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    for (NSNumber *n in Rates()) {
        NSString *name = RateTitle(n.doubleValue);
        if (_speed == n.doubleValue) name = [@"✓  " stringByAppendingString:name];
        [menu addAction:[UIAlertAction actionWithTitle:name style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
            self->_speed = n.doubleValue;
            [Prefs() setObject:n forKey:speedKey];
            [self->_rate setTitle:RateTitle(self->_speed) forState:UIControlStateNormal];
            if (self->_player.rate > 0) self->_player.rate = (float)self->_speed;
        }]];
    }
    [self presentMenu:menu from:_rate];
}
-(void)chooseQuality {
    UIAlertController *menu = [UIAlertController alertControllerWithTitle:@"Качество видео" message:@"Настройка сохранится для следующих серий" preferredStyle:UIAlertControllerStyleActionSheet];
    NSArray *keys = [_streams.allKeys sortedArrayUsingComparator:^NSComparisonResult(NSString *a, NSString *b) {
        return [b compare:a options:NSNumericSearch];
    }];
    for (NSString *key in keys) {
        NSString *title = QualityName(key);
        if ([key isEqualToString:_quality]) title = [@"✓  " stringByAppendingString:title];
        [menu addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
            [Prefs() setInteger:playback::resolution(key.UTF8String) forKey:capKey];
            if ([key isEqualToString:self->_quality] && !self->_failed) return;
            double position = playback::switchPosition([self currentTime],self->_resumeAt,self->_ready,self->_seeking);
            [self saveProgress];
            [self->_tried removeAllObjects];
            [self openQuality:key at:position];
        }]];
    }
    [self presentMenu:menu from:_qualityButton];
}
-(void)chooseEpisode {
    AXEpisodePicker *picker = [[AXEpisodePicker alloc] initWithStyle:UITableViewStylePlain];
    picker.navigationItem.titleView = AXPlaybackTitle(@"Серии",[NSString stringWithFormat:@"%@ · %@",_voice,_source]);
    NSMutableArray *entries = [NSMutableArray array];
    for (NSInteger i=0;i<(NSInteger)_episodes.size();++i) {
        auto ep = _episodes[i];
        double time = [PlayerViewController progressForRelease:_releaseID source:_sourceID position:ep->position];
        NSString *detail = i == _index ? @"Сейчас воспроизводится" : time > 0 ?
            [@"Продолжить с " stringByAppendingString:[PlayerViewController timeString:time]] :
            ep->is_watched ? @"Просмотрено" : @"Смотреть";
        [entries addObject:@{@"name":[self episodeTitle:i],@"watched":@(ep->is_watched),@"filler":@(ep->is_filler),@"detail":detail}];
    }
    picker.entries = entries;
    picker.selected = _index;
    __weak PlayerViewController *weakSelf = self;
    NSUInteger generation = _generation;
    picker.choose = ^(NSInteger index) {
        PlayerViewController *player = weakSelf;
        if (player && !player->_closing && generation == player->_generation) [player loadEpisode:index];
    };
    [self presentViewController:[[UINavigationController alloc] initWithRootViewController:picker] animated:YES completion:nil];
}
-(void)changePlaybackSource:(anixart::EpisodeSourceID)source name:(NSString*)name type:(anixart::EpisodeTypeID)type voice:(NSString*)voice {
    const auto releaseID = _releaseID;
    const int32_t position = _episodes[_index]->position;
    const NSUInteger generation = _generation, request = ++_sourceRequest;
    __block std::vector<anixart::Episode::Ptr> list;
    [self showNotice:@"Проверяем наличие серии…"];
    [[LibanixartApi sharedInstance] asyncCall:^BOOL(anixart::Api *api) {
        for (auto ep : api->episodes().get_release_episodes(releaseID,type,source,anixart::Episode::Sort::FromLeast))
            if (ep) list.push_back(ep);
        return NO;
    } completion:^(BOOL failed) {
        if (self->_closing || generation != self->_generation || request != self->_sourceRequest) return;
        if (failed) { [self showNotice:@"Источник недоступен"]; return; }
        NSInteger match = NSNotFound;
        for (size_t i=0;i<list.size();++i) if (list[i]->position == position) { match = i; break; }
        if (match == NSNotFound) { [self showNotice:@"Этой серии нет в источнике"]; return; }
        double time = playback::switchPosition([self currentTime],self->_resumeAt,self->_ready,self->_seeking);
        BOOL resume = self->_failed || self->_wantsPlay;
        [self saveProgress];
        // Never save the old item's timestamp under the replacement source.
        self->_ready = NO;
        self->_episodes = std::move(list);
        self->_sourceID = source;
        self->_typeID = type;
        self->_source = name;
        self->_voice = voice;
        [self loadEpisode:match];
        self->_resumeAt = playback::valid(time) ? time : 0;
        self->_wantsPlay = resume;
    }];
}
-(void)showPlaybackChoicesForType:(anixart::EpisodeTypeID)type voice:(NSString*)voice choosingVoice:(BOOL)voices {
    const auto releaseID = _releaseID;
    const NSUInteger generation = _generation, request = ++_sourceRequest;
    NSMutableArray<NSDictionary*> *choices = [NSMutableArray array];
    [self showNotice:voices ? @"Ищем озвучки…" : @"Ищем источники…"];
    [[LibanixartApi sharedInstance] asyncCall:^BOOL(anixart::Api *api) {
        if (voices) {
            for (auto item : api->episodes().get_release_types(releaseID)) if (item)
                [choices addObject:AXVoiceEntry(item)];
        } else {
            for (auto item : api->episodes().get_release_sources(releaseID,type)) if (item)
                [choices addObject:AXSourceEntry(item)];
        }
        return NO;
    } completion:^(BOOL failed) {
        if (self->_closing || generation != self->_generation || request != self->_sourceRequest) return;
        if (failed || !choices.count) { [self showNotice:@"Нет доступных вариантов"]; return; }
        if (self.presentedViewController && !self.presentedViewController.isBeingDismissed) return;
        AXChoiceList *list = [[AXChoiceList alloc] initWithStyle:UITableViewStylePlain];
        list.inPlayer = YES;
        list.voices = voices;
        list.context = [self episodeTitle:self->_index];
        list.heading = voices ? nil : voice;
        list.items = choices;
        if (voices) list.selectedID = @(static_cast<int64_t>(self->_typeID));
        else if (static_cast<int64_t>(type) == static_cast<int64_t>(self->_typeID))
            list.selectedID = @(static_cast<int64_t>(self->_sourceID));
        NSNumber *active = list.selectedID;
        __weak PlayerViewController *owner = self;
        list.pick = ^(NSDictionary *entry) {
            [owner dismissViewControllerAnimated:YES completion:^{
                PlayerViewController *player = owner;
                if (!player || player->_closing || generation != player->_generation || request != player->_sourceRequest) return;
                int64_t value = [entry[@"id"] longLongValue];
                NSString *name = entry[@"name"];
                if (voices) [player showPlaybackChoicesForType:anixart::EpisodeTypeID(value) voice:name choosingVoice:NO];
                else if ([active isEqual:entry[@"id"]]) [player retry];
                else [player changePlaybackSource:anixart::EpisodeSourceID(value) name:name type:type voice:voice];
            }];
        };
        void (^present)(void) = ^{
            if (!self->_closing && generation == self->_generation && !self.presentedViewController)
                [self presentViewController:[[UINavigationController alloc] initWithRootViewController:list] animated:YES completion:nil];
        };
        if (self.presentedViewController.isBeingDismissed && self.presentedViewController.transitionCoordinator)
            [self.presentedViewController.transitionCoordinator animateAlongsideTransition:nil completion:^(id<UIViewControllerTransitionCoordinatorContext> context) { present(); }];
        else present();
    }];
}
-(void)options {
    UIAlertController *menu = [UIAlertController alertControllerWithTitle:@"Воспроизведение" message:_source preferredStyle:UIAlertControllerStyleActionSheet];
    [menu addAction:[UIAlertAction actionWithTitle:@"Сменить озвучку" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        [self showPlaybackChoicesForType:self->_typeID voice:self->_voice choosingVoice:YES];
    }]];
    [menu addAction:[UIAlertAction actionWithTitle:@"Сменить источник" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        [self showPlaybackChoicesForType:self->_typeID voice:self->_voice choosingVoice:NO];
    }]];
    NSString *timerTitle = @"Таймер сна";
    if (_sleepAfterEpisode) timerTitle = @"Таймер сна · до конца серии";
    else if (_sleepDeadline > 0) timerTitle = [NSString stringWithFormat:@"Таймер сна · %@",[PlayerViewController timeString:MAX(0,_sleepDeadline-CACurrentMediaTime())]];
    [menu addAction:[UIAlertAction actionWithTitle:timerTitle style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"Таймер сна" message:nil preferredStyle:UIAlertControllerStyleActionSheet];
        for (NSNumber *number in @[@15,@30,@45,@60,@(-1),@0]) {
            int minutes = number.intValue;
            NSString *title = minutes > 0 ? [NSString stringWithFormat:@"%d мин",minutes] : (minutes ? @"До конца серии" : @"Выключить");
            [sheet addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(UIAlertAction *choice) {
                self->_sleepAfterEpisode = minutes == -1;
                self->_sleepDeadline = minutes > 0 ? CACurrentMediaTime()+minutes*60 : 0;
                [self showNotice:minutes ? [@"Таймер · " stringByAppendingString:title] : @"Таймер выключен"];
            }]];
        }
        [self presentMenu:sheet from:self->_more];
    }]];
    BOOL autoNext = [Prefs() boolForKey:nextKey];
    [menu addAction:[UIAlertAction actionWithTitle:autoNext ? @"Выключить автопереход" : @"Включить автопереход" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        [Prefs() setBool:!autoNext forKey:nextKey];
    }]];
    if (_ready) {
        int amount = playback::opening((int)[Prefs() integerForKey:openingKey]);
        if ([self length]-[self currentTime] > amount+5) {
            NSString *skip = [NSString stringWithFormat:@"Пропустить %d с",amount];
            [menu addAction:[UIAlertAction actionWithTitle:skip style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) { [self skipOpening]; }]];
        }
        [menu addAction:[UIAlertAction actionWithTitle:@"Начать сначала" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
            self->_wantsPlay = YES;
            [self seek:0];
        }]];
        AVPlayerItem *current = _player.currentItem;
        AVMediaSelectionGroup *audio = [current.asset mediaSelectionGroupForMediaCharacteristic:AVMediaCharacteristicAudible];
        if (audio.options.count > 1) {
            AVMediaSelectionOption *active = [current.currentMediaSelection selectedMediaOptionInMediaSelectionGroup:audio];
            for (AVMediaSelectionOption *track in audio.options) {
                NSString *name = [NSString stringWithFormat:@"Звук · %@%@",track.displayName,[active isEqual:track] ? @" ✓" : @""];
                [menu addAction:[UIAlertAction actionWithTitle:name style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
                    if (current == self->_player.currentItem) [current selectMediaOption:track inMediaSelectionGroup:audio];
                }]];
            }
        }
        AVMediaSelectionGroup *group = [_player.currentItem.asset mediaSelectionGroupForMediaCharacteristic:AVMediaCharacteristicLegible];
        if (group.options.count) {
            AVPlayerItem *item = _player.currentItem;
            if (group.allowsEmptySelection) {
                [menu addAction:[UIAlertAction actionWithTitle:@"Выключить субтитры" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
                    [item selectMediaOption:nil inMediaSelectionGroup:group];
                }]];
            }
            for (AVMediaSelectionOption *option in group.options) {
                NSString *label = [@"Субтитры · " stringByAppendingString:option.displayName];
                [menu addAction:[UIAlertAction actionWithTitle:label style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
                    [item selectMediaOption:option inMediaSelectionGroup:group];
                }]];
            }
        }
    }
    [menu addAction:[UIAlertAction actionWithTitle:@"Обновить ссылки" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        [self retry];
    }]];
    [self presentMenu:menu from:_more];
}
@end
